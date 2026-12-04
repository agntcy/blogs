# Agentic resources across environments: lab files

The files for the post "Agentic Resources Across Environments" on
[blogs.agntcy.org](https://blogs.agntcy.org).
Follow the post from this folder: it starts with `source setup.sh` and ends with
`source "$DEMO/teardown.sh"`.

| File | What it is |
| --- | --- |
| `setup.sh`, `teardown.sh` | Start and remove the lab in `./.lab`. Need Docker, `cosign`, `jq`, `curl`, `uv` and internet access |
| `nodes/` | Configuration for each Directory Node: platform, partner and laptop |
| `schema/caipe/` | Sample OASF extension for the CAIPE platform module |
| `platform-tools/` | Sample platform team repository with agentic resources |
| `private-tools/` | Sample local tools repository with agentic resources |
| `pipelines/` | The CI/CD workflows, and the sample scripts they run |
