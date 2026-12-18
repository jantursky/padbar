// Builds the pages that mirror files kept elsewhere in the repository.
import { existsSync, readFileSync, writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";

const path = (relative) => fileURLToPath(new URL(relative, import.meta.url));
const repo = "https://github.com/jantursky/padbar/blob/main";

// MDX has no indented code blocks and reads `<` and `{` as code.
function toMdx(markdown) {
  const lines = markdown.replace(/^# .*\n+/, "").split("\n");
  const out = [];
  let fenced = false;
  let indented = false;
  for (const [index, line] of lines.entries()) {
    if (line.startsWith("```")) fenced = !fenced;
    const code = !fenced && line.startsWith("    ") && (indented || lines[index - 1] === "");
    if (code !== indented) out.push("```");
    indented = code;
    if (code) out.push(line.slice(4));
    else if (fenced || line.startsWith("```")) out.push(line);
    else
      out.push(
        line
          .split(/(`[^`]*`)/)
          .map((part) => (part.startsWith("`") ? part : part.replace(/[<{]/g, "\\$&")))
          .join(""),
      );
  }
  if (indented) out.push("```");
  return out.join("\n").trim();
}

function page(source, target, frontmatter, edit = (text) => text) {
  if (!existsSync(path(source))) return;
  const note = `{/* Generated from ${source.replace("../../../", "")} by scripts/sync.mjs. Do not edit. */}`;
  const body = edit(toMdx(readFileSync(path(source), "utf8")));
  writeFileSync(path(target), `---\n${frontmatter}\n---\n\n${note}\n\n${body}\n`);
}

page(
  "../../../docs/PROTOCOL.md",
  "../docs/protocol.mdx",
  "title: Protocol\ndescription: The Android TV Remote protocol, version 2, as Padbar uses it.\nsidebar:\n  order: 8",
  (text) =>
    text
      .replace("`NOTICE`", `[\`NOTICE\`](${repo}/NOTICE)`)
      .replace(/`(Protos\/\w+\.proto)`/g, `[\`$1\`](${repo}/$1)`),
);

page(
  "../../../CHANGELOG.md",
  "../docs/changelog.mdx",
  "title: Changelog\ndescription: Notable changes to Padbar, PadbarKit and padbarctl.\nsidebar:\n  order: 9",
);
