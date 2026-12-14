import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { existsSync, mkdtempSync, readFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { test } from "node:test";
import { fileURLToPath } from "node:url";

const deckDirectory = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const deckUrl =
  "https://sheeeng.github.io/slides/reproducible-container-builds-with-nix-on-google-cloud-build/";
const agendaUrl =
  "https://my.doag.org/events/devland/2027/agenda/#agendaId.9384#eventDay.1804201200.";

const source = readFileSync(join(deckDirectory, "PITCHME.md"), "utf8");
const frontMatterMatch = source.match(/^---\n([\s\S]*?)\n---\n/);
assert.ok(frontMatterMatch, "PITCHME.md must start with front matter");
const frontMatter = frontMatterMatch[1];
const body = source
  .slice(frontMatterMatch[0].length)
  .replace(/<style>[\s\S]*?<\/style>/, "");

test("front matter has the required keys", () => {
  for (const key of ["marp", "title", "description", "theme", "author", "header", "footer", "paginate"]) {
    assert.match(frontMatter, new RegExp(`^${key}: `, "m"), `missing ${key}`);
  }
  assert.match(frontMatter, /^marp: true$/m);
  assert.match(frontMatter, /^theme: uncover$/m);
});

test("header links the deck and the event", () => {
  const header = frontMatter.match(/^header: (.*)$/m)[1];
  assert.ok(header.includes(deckUrl), "header must link the deck URL");
  assert.ok(header.includes(agendaUrl), "header must link the DevLand 2027 agenda");
});

test("deck has no placeholders and no em dash", () => {
  assert.doesNotMatch(body, /\b(TODO|TBD|FIXME)\b/);
  assert.doesNotMatch(body, /—/);
});

test("deck builds to HTML", () => {
  const output = join(mkdtempSync(join(tmpdir(), "deck-")), "index.html");
  execFileSync(
    "node",
    [resolve(deckDirectory, "../../scripts/marp-with-git-sha.mjs"), "PITCHME.md", "--output", output],
    { cwd: deckDirectory, stdio: "pipe" },
  );
  assert.ok(existsSync(output));
  assert.match(
    readFileSync(output, "utf8"),
    /<title>Reproducible Container Builds with Nix on Google Cloud Build<\/title>/,
  );
});

function countSlides(text) {
  return text.replace(/^```[\s\S]*?^```/gm, "").split(/^---$/m).length;
}

test("deck has between 15 and 30 slides", () => {
  const count = countSlides(body);
  assert.ok(count >= 15 && count <= 30, `found ${count} slides`);
});
