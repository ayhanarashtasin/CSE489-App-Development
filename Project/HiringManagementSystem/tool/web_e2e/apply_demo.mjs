// Fills the real form of a given link with the synthetic CV. Env: WEB_URL, CV_PATH, EMAIL, SHOT.
import puppeteer from "puppeteer-core";
const browser = await puppeteer.launch({
  executablePath: process.env.CHROME || "C:/Program Files/Google/Chrome/Application/chrome.exe",
  headless: true, args: ["--no-sandbox"],
});
try {
  const page = await browser.newPage();
  await page.setViewport({ width: 390, height: 844, deviceScaleFactor: 2, isMobile: true });
  await page.goto(process.env.WEB_URL, { waitUntil: "networkidle0" });
  await page.screenshot({ path: process.env.SHOT + "_form.png", fullPage: true });
  await page.type("#f_fullName", "Rahim Uddin");
  await page.type("#f_email", process.env.EMAIL);
  await page.type("#f_phone", "+880 1700 000000");
  await page.type("#f_university", "Example University");
  await page.type("#f_cgpa", "3.62");
  await page.type("#f_degree", "BSc in Computer Science and Engineering");
  await (await page.$("#f_cv")).uploadFile(process.env.CV_PATH);
  await page.click("#f_consent");
  await page.click("button.primary");
  await page.waitForFunction(() => document.querySelector("h1")?.textContent === "Application received" ||
    document.querySelector(".banner:not([hidden])"), { timeout: 60000 });
  console.log(await page.$eval("h1", (n) => n.textContent));
  await page.screenshot({ path: process.env.SHOT + "_done.png", fullPage: true });
} finally { await browser.close(); }
