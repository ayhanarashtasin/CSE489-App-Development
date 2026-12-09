// Drives the public form in headless Chrome. Env: WEB_URL, CV_PATH, MODE (fill|closed|invalid), SHOT (optional).
import puppeteer from "puppeteer-core";

const chrome = process.env.CHROME || "C:/Program Files/Google/Chrome/Application/chrome.exe";
const url = process.env.WEB_URL;
const mode = process.env.MODE || "fill";
const result = { problems: [] };

const browser = await puppeteer.launch({ executablePath: chrome, headless: true, args: ["--no-sandbox"] });
try {
  const page = await browser.newPage();
  await page.setViewport({ width: 390, height: 844, deviceScaleFactor: 2, isMobile: true });
  page.on("console", (m) => { if (["error", "warning"].includes(m.type())) result.problems.push(`console ${m.type()}: ${m.text()}`); });
  page.on("pageerror", (e) => result.problems.push(`pageerror: ${e.message}`));
  page.on("requestfailed", (r) => result.problems.push(`requestfailed: ${r.url()} ${r.failure()?.errorText}`));

  await page.goto(url, { waitUntil: "networkidle0" });
  result.title = await page.title();
  result.h1 = await page.$eval("h1", (n) => n.textContent);

  if (mode === "closed") {
    result.body = await page.$eval("main", (n) => n.innerText);
  } else {
    // 1. Submitting an empty form shows errors and does not call the server.
    await page.click("button.primary");
    result.emptyErrors = await page.$$eval(".error:not([hidden])", (nodes) => nodes.map((n) => n.textContent));
    result.focusId = await page.evaluate(() => document.activeElement && document.activeElement.id);
    if (process.env.SHOT) await page.screenshot({ path: process.env.SHOT.replace(".png", "_errors.png"), fullPage: true });

    if (mode === "fill") {
      await page.type("#f_fullName", "Browser Tester");
      await page.type("#f_email", process.env.EMAIL || "browser@example.test");
      await page.type("#f_phone", "+880 1700 111111");
      await page.select("#f_university", "Example University");
      await page.type("#f_cgpa", "3.7");
      await page.type("#f_cover", "I would like to grow as a data analyst.");
      await page.click("#f_relocate input[value='Yes']");
      const input = await page.$("#f_cv");
      await input.uploadFile(process.env.CV_PATH);
      await page.click("#f_consent");
      result.errorsAfterFill = await page.$$eval(".error:not([hidden])", (nodes) => nodes.map((n) => n.textContent));
      if (process.env.SHOT) await page.screenshot({ path: process.env.SHOT.replace(".png", "_filled.png"), fullPage: true });
      await page.click("button.primary");
      await page.waitForFunction(() => document.querySelector("h1")?.textContent === "Application received" ||
        document.querySelector(".banner:not([hidden])"), { timeout: 60000 });
      result.finalH1 = await page.$eval("h1", (n) => n.textContent);
      result.banner = await page.$eval(".banner", (n) => (n.hidden ? "" : n.textContent)).catch(() => "");
      if (process.env.SHOT) await page.screenshot({ path: process.env.SHOT.replace(".png", "_done.png"), fullPage: true });
    }
  }
} finally {
  await browser.close();
}
console.log(JSON.stringify(result));
