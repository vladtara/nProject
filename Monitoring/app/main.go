package main

import (
	"fmt"
	"log"
	"net/http"
	"time"
)

var version string

func main() {
	if version == "" {
		log.Fatal("set version at build time")
	}
	http.HandleFunc("GET /{$}", func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "text/plain; charset=utf-8")
		w.Header().Set("Cache-Control", "no-store")
		if version == "2.0.0" {
			w.Header().Set("X-Release", version)
		}
		fmt.Fprintf(w, "Version: %s", version)
	})
	server := &http.Server{Addr: ":8080", ReadHeaderTimeout: 5 * time.Second}
	log.Fatal(server.ListenAndServe())
}
