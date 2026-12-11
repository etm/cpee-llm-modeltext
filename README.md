# CPEE-LLM-MODELTEXT

An intent plugin for [cpee-llm](../cpee-llm) that writes the current process
model as text into the chat of the cloud process execution engine (cpee.org),
built with [riddl](https://github.com/etm/riddl).

It exposes one resource per conversion:

```
PUT /poe/      depth first text, extended (references to gateways, e.g. PG1, D1)
PUT /por/      depth first text, reduced
PUT /bf/       breadth first text (enumerations)
PUT /mermaid/  mermaid flowchart
PUT /llm/      fluent natural language, written by an LLM
```

Each takes:

* `user_input` — `text/plain`, the user input (not used for the conversion).
* `llm` — `text/plain`, the LLM to use (only used by `/llm/`).
* `dslx` — `text/xml`, the CPEE process model.

and returns the text as `text/plain` (`response`). `poe`, `por`, `bf` and
`mermaid` are converted locally with
[cpee-transformation](../cpee-transformation); `llm` is forwarded to the
`/text/llm/` endpoint of cpee-llm. The `CPEE-LLM-Used-Tokens` header is always
set.

## Installation

* gem install cpee-llm-modeltext

## Scaffold a local install

* cd ~/run
* cpee-llm-modeltext new llm-modeltext

## Configuration

The `llm-modeltext.conf` (YAML) sits next to the `llm-modeltext` daemon script
and is loaded automatically on startup:

```yaml
:text_llm_endpoint: http://localhost:9305/text/llm/
```

* `text_llm_endpoint` — the cpee-llm endpoint `/llm/` is forwarded to.
  Defaults to `http://localhost:9305/text/llm/` if not set.

Options can also be overridden on the command line:

```
./llm-modeltext -o port=9362 -o text_llm_endpoint=http://localhost:9305/text/llm/ -v start
```

## Plugin registration

Register the resources in the `plugins.json` of cpee-llm, e.g.:

```json
{
  "id": 6,
  "priority": 2,
  "url": "https://echo.bpm.in.tum.de/services/llm/modeltext/poe/",
  "description": "...",
  "required_input": [ "model" ],
  "output_template": "%%%",
  "output": "chat"
}
```
