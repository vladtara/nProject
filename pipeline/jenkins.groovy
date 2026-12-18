// Run trusted repository code on the single executor of this lab's Jenkins controller.
pipeline {
  agent { label 'built-in' }

  parameters {
    choice(name: 'OS', choices: ['linux', 'darwin', 'windows'], description: 'Target operating system')
    choice(name: 'ARCH', choices: ['amd64', 'arm64'], description: 'Target CPU architecture')
    booleanParam(name: 'SKIP_TESTS', defaultValue: false, description: 'Skip native Go tests')
    booleanParam(name: 'SKIP_LINT', defaultValue: false, description: 'Skip go vet')
  }

  options {
    skipDefaultCheckout()
    disableConcurrentBuilds()
    timeout(time: 15, unit: 'MINUTES')
    buildDiscarder(logRotator(numToKeepStr: '10'))
  }

  stages {
    stage('Checkout') {
      steps {
        deleteDir()
        checkout scm
        script {
          if (!(params.OS in ['linux', 'darwin', 'windows']) || !(params.ARCH in ['amd64', 'arm64'])) {
            error('Unsupported target platform')
          }
          // The first SCM run has parameter defaults before Jenkins exports shell variables.
          env.TARGET_OS = params.OS
          env.TARGET_ARCH = params.ARCH
          env.BINARY = "bin/kbot-${params.OS}-${params.ARCH}" + (params.OS == 'windows' ? '.exe' : '')
          currentBuild.description = "${params.OS}/${params.ARCH}"
        }
        sh 'go version && git rev-parse HEAD'
      }
    }
    stage('Test') {
      when { expression { !params.SKIP_TESTS } }
      steps {
        dir('kbot') {
          sh 'go test -count=1 ./...'
        }
      }
    }
    stage('Lint') {
      when { expression { !params.SKIP_LINT } }
      steps {
        dir('kbot') {
          sh 'go vet ./...'
        }
      }
    }
    stage('Build') {
      steps {
        sh '''
          set -eu
          make build GOOS="$TARGET_OS" GOARCH="$TARGET_ARCH"
          test -s "$BINARY"
          go version -m "$BINARY" > build-info.txt
          grep -F "GOOS=$TARGET_OS" build-info.txt
          grep -F "GOARCH=$TARGET_ARCH" build-info.txt
          sha256sum "$BINARY" > "$BINARY.sha256"
        '''
        archiveArtifacts artifacts: "${env.BINARY},${env.BINARY}.sha256", fingerprint: true
      }
    }
  }
}
