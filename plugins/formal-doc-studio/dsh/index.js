/**
 * formal-doc-studio 的 DeepSeek Harness bundle。
 *
 * 动态读取包内 `skills/` 下各 SKILL.md 的 frontmatter 注册为 bundled skill provider，
 * 确保内容单一真源；包内 `../../templates/` 相对路径通过 resourceBase 正确解析。
 *
 * @module formal-doc-studio-dsh
 */
import { readdir, readFile } from "node:fs/promises";
import { fileURLToPath } from "node:url";
import { BUNDLED_SKILL_RANK } from "@deepseek-ai/dsh-skill";

export const name = "formal-doc-studio";
export const inject = ["skills"];

const PROVIDER_NAME = "formal-doc-studio";
const SKILLS_DIR_URL = new URL("./skills/", import.meta.url);

function parseFrontmatter(text) {
  const match = /^---\r?\n([\s\S]*?)\r?\n---/.exec(text);
  const fields = {};
  if (!match) return fields;
  for (const line of match[1].split(/\r?\n/)) {
    const pair = /^([\w-]+):\s*(.+)$/.exec(line);
    if (pair) fields[pair[1]] = pair[2].trim().replace(/^['"]|['"]$/g, "");
  }
  return fields;
}

let candidatesCache;

async function listCandidates() {
  candidatesCache ??= (async () => {
    const entries = await readdir(SKILLS_DIR_URL, { withFileTypes: true });
    const candidates = [];
    for (const entry of entries) {
      if (!entry.isDirectory()) continue;
      const locator = new URL(`./${entry.name}/SKILL.md`, SKILLS_DIR_URL);
      const frontmatter = parseFrontmatter(await readFile(locator, "utf8"));
      if (!frontmatter.name || !frontmatter.description) continue;
      candidates.push({
        name: frontmatter.name,
        description: frontmatter.description,
        ...(frontmatter.whenToUse ? { whenToUse: frontmatter.whenToUse } : {}),
        invocation: { modelInvocable: true, userInvocable: true },
        provider: PROVIDER_NAME,
        source: "bundled",
        resourceBase: {
          kind: "directory",
          path: fileURLToPath(new URL(`./${entry.name}/`, SKILLS_DIR_URL)),
        },
        rank: BUNDLED_SKILL_RANK,
        locator,
      });
    }
    return candidates;
  })();
  return candidatesCache;
}

const provider = {
  name: PROVIDER_NAME,
  list: listCandidates,
  async get(candidate) {
    const candidates = await listCandidates();
    const known = candidates.find((item) => item.name === candidate?.name);
    if (!known) throw new Error(`formal-doc-studio: 未知技能 ${candidate?.name ?? "(空)"}`);
    return {
      name: known.name,
      description: known.description,
      ...(known.whenToUse ? { whenToUse: known.whenToUse } : {}),
      invocation: known.invocation,
      provider: known.provider,
      source: known.source,
      resourceBase: known.resourceBase,
      content: await readFile(known.locator, "utf8"),
    };
  },
};

export function apply(ctx) {
  ctx.skills.registerProvider(() => provider);
}
