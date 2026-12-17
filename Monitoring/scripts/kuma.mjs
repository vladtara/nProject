import { io } from "socket.io-client";
import { randomBytes } from "node:crypto";
import fs from "node:fs";
import { setTimeout as sleep } from "node:timers/promises";

const base = process.env.KUMA_URL;
const action = process.argv[2];
const slug = "module5";
const title = "Module 5 · Kubernetes rollout";
const passwordFile = ".state/kuma-password";
const username = "lab-admin";

async function get(path) {
  const res = await fetch(base + path, {signal: AbortSignal.timeout(8000)});
  if (!res.ok) throw Error(path + " HTTP " + res.status);
  return res.json();
}

async function configure() {
  if ((await get("/setup-database-info")).needSetup) {
    const res = await fetch(base + "/setup-database", {
      method: "POST", headers: {"Content-Type":"application/json"},
      body: JSON.stringify({dbConfig:{type:"sqlite"}})
    });
    if (!res.ok) throw Error("Database setup failed");
    for (let i=0; i<45; i++) {
      await sleep(1000);
      const info = await get("/setup-database-info").catch(() => null);
      if (info && !info.needSetup) break;
    }
  }
  const socket = io(base, {transports:["websocket"], extraHeaders:{Origin:base}, reconnection:false});
  let monitors;
  socket.on("monitorList", list => { monitors = list; });
  const call = async (event, ...args) => {
    const res = await socket.timeout(20000).emitWithAck(event, ...args);
    if (res?.ok === false) throw Error(event + ": " + res.msg);
    return res;
  };
  try {
    await new Promise((resolve,reject) => socket.once("connect",resolve).once("connect_error",reject));
    const setup = await call("needSetup");
    if (setup && !fs.existsSync(passwordFile)) {
      fs.writeFileSync(passwordFile, randomBytes(24).toString("base64url")+"!5aA", {mode:0o600,flag:"wx"});
    }
    const password = fs.readFileSync(passwordFile,"utf8").trim();
    if (setup) await call("setup",username,password);
    await call("login",{username,password,token:""});
    if (action === "init") return;
    await call("getMonitorList");
    const url = "http://" + fs.readFileSync(".state/ip","utf8").trim() + "/";
    const list = [];
    for (const v of ["1.0.0","2.0.0"]) {
      const keyword = "Version: "+v;
      const name = "Keyword · "+keyword;
      const current = Object.values(monitors).find(m => m.name === name);
      if (current && (current.type !== "keyword" || current.keyword !== keyword || current.url !== url)) {
        throw Error("Conflicting monitor " + name);
      }
      let id = current?.id;
      if (!id && ((v === "1.0.0" && action === "blue") || (v === "2.0.0" && action === "green"))) {
        const response = await fetch(url, {signal:AbortSignal.timeout(5000)});
        if (!response.ok || await response.text() !== keyword) throw Error("Unexpected live response");
        const added = await call("add", {name, type:"keyword", keyword, url, method:"GET",
          interval:5, retryInterval:5, timeout:3, maxretries:0, maxredirects:0,
          active:true, accepted_statuscodes:["200"], notificationIDList:{}, conditions:[],
          kafkaProducerBrokers:[], kafkaProducerSaslOptions:{}, rabbitmqNodes:[]});
        id = added.monitorID;
      }
      if (id) list.push({id,sendUrl:true});
    }
    if (!list.length || (action === "green" && list.length !== 2)) throw Error("Run blue first");
    const page = await fetch(base+"/api/status-page/"+slug);
    if (page.status === 404) await call("addStatusPage",title,slug);
    const {config} = await call("getStatusPage",slug);
    config.title = title;
    config.theme = "dark";
    config.description = "LoadBalancer · "+url+" · HTTP 200 + keyword · every 5 seconds";
    config.footerText = "Blue → Canary (75/25) → Green. After cutover only the v2 keyword should match.";
    if (action === "green") {
      const phases = ["blue", "canary", "green"].map(name =>
        JSON.parse(fs.readFileSync(".state/"+name+".json","utf8")));
      if (phases.some(p=>p.url !== url)) throw Error("Inconsistent traffic samples");
      const counts = phases.map(p => p.phase + " " + p.v2 + "/" + p.requests).join(" → ");
      config.description += "\n\nMeasured v2 responses · " + counts;
      config.footerText = "Cutover complete. The v1 keyword is expected to be DOWN because this IP now serves only v2.";
    }
    config.showPoweredBy = true;
    await call("saveStatusPage",slug,config,"/icon.svg",[{name:"Version checks",monitorList:list}]);
    console.log("Kuma monitors",list.map(m=>m.id),url);
  } finally { socket.close(); }
}
if (["init","blue","green"].includes(action)) await configure();
else if (!action.startsWith("capture-")) throw Error("Unknown Kuma task");

async function capture(label) {
  const chromium = (await import("@sparticuz/chromium")).default;
  const {chromium: pw} = await import("playwright-core");
  const browser = await pw.launch({args:chromium.args, executablePath:await chromium.executablePath(), headless:true});
  try {
    const page = await browser.newPage({viewport:{width:1480,height:770}, timezoneId:"Europe/Kyiv",locale:"en-US"});
    // Request fresh Kuma data, including when its public one-minute cache is warm.
    await page.route("**/api/status-page/**", route => {
      const url = new URL(route.request().url());
      url.searchParams.set("time", Date.now());
      return route.continue({url: url.href});
    });
    await page.goto(base+"/status/"+slug+"?time="+Date.now(), {waitUntil:"networkidle"});
    await page.getByText("Keyword · Version: 1.0.0").first().waitFor();
    if (label === "green") await page.getByText("Keyword · Version: 2.0.0").first().waitFor();
    await page.waitForTimeout(1500);
    console.log(await page.locator("body").innerText());
    await page.screenshot({path:"evidence/"+label+".png",fullPage:true});
  } finally { await browser.close(); }
}

if (action.startsWith("capture-")) {
  const phase=action.slice(8);
  if (!["blue","green"].includes(phase)) throw Error("Unknown phase");
  const activePhase = fs.readFileSync(".state/phase","utf8").trim();
  if (activePhase !== phase && !(activePhase === "prepare" && phase === "blue")) throw Error("Wrong rollout phase");
  const page = await get("/api/status-page/"+slug+"?time="+Date.now());
  const list = page.publicGroupList[0].monitorList;
  const ip = fs.readFileSync(".state/ip","utf8").trim();
  const green = phase === "green";
  if (list.length !== (green ? 2 : 1) || list.some(m => m.type !== "keyword" || m.url !== "http://"+ip+"/")) {
    throw Error("Check monitor list and LoadBalancer address");
  }
  const since = Date.parse(JSON.parse(fs.readFileSync(".state/"+phase+".json")).utc);
  for (let i=0; i<48; i++) {
    const {heartbeatList} = await get("/api/status-page/heartbeat/"+slug+"?time="+Date.now());
    const ready = list.every((monitor,index) => {
      const beats = heartbeatList[monitor.id].filter(b=>Date.parse(b.time+"Z") >= since);
      const wanted = green && index === 0 ? 0 : 1;
      return beats.length >= 6 && beats.slice(-6).every(b=>b.status===wanted);
    });
    if (ready) {
      await capture(phase);
      fs.writeFileSync("evidence/"+phase+"-history.json", JSON.stringify({list,heartbeatList},null,2)+"\n");
      break;
    }
    if (i === 47) throw Error("Missing six expected Kuma checks after measurement");
    await sleep(2500);
  }
}
