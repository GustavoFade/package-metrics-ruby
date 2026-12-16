# Contract — MCP Tools

**Feature**: `004-mcp-server` | **Date**: 2026-12-15

The server exposes exactly two tools. Schemas are advertised through
`tools/list`; arguments are validated against them before adapter code runs
(`additionalProperties: false`). Tool arguments arrive as Ruby hashes with symbol
keys at every nesting level.

## Tool 1: `analyze_project`

**Description (advertised)**: Runs PackageMetrics' static architecture analysis
on one or more Ruby paths and returns the complete metrics payload plus a
human-readable summary. The analyzed code is never executed. Every path must
exist and be a directory or a `.rb` file, and at least one supplied path must
contain a Ruby file. Paths are resolved from the server's working directory.

### Input schema

```json
{
  "type": "object",
  "properties": {
    "paths": {
      "type": "array",
      "description": "Ruby paths to analyze: directories or .rb files, relative to the server's working directory or absolute. Required and must not be empty.",
      "items": { "type": "string", "minLength": 1 },
      "minItems": 1
    },
    "grouping": {
      "type": "string",
      "description": "Metric aggregation level. Defaults to the configuration file value or 'namespace'.",
      "enum": ["namespace", "file", "class"],
      "default": "namespace"
    },
    "exclude": {
      "type": "array",
      "description": "Additional exclusion globs applied to relative paths. Added to the configuration file's exclusions.",
      "items": { "type": "string", "minLength": 1 }
    },
    "config": {
      "type": "string",
      "description": "Configuration file path. When omitted, .package_metrics.yml in the server's working directory is used if present.",
      "minLength": 1
    },
    "threshold_distance": {
      "type": "number",
      "description": "Informational distance threshold; does not enable the gate.",
      "minimum": 0,
      "maximum": 1
    },
    "threshold_afferent": {
      "type": "integer",
      "description": "Informational Ca threshold; does not change success or failure.",
      "minimum": 0
    },
    "threshold_efferent": {
      "type": "integer",
      "description": "Informational Ce threshold; does not change success or failure.",
      "minimum": 0
    },
    "fail_above_distance": {
      "type": "number",
      "description": "Distance gate: the result reports a violation when any package has D greater than this value. Also sets the distance threshold, matching the CLI.",
      "minimum": 0,
      "maximum": 1
    }
  },
  "required": ["paths"],
  "additionalProperties": false
}
```

### Success response

- **Text content**: the terminal summary (`Report::Summary`), followed by a
  `Warnings:` section when configuration warnings exist, followed by a
  `Distance gate:` line when `fail_above_distance` is configured (passed or
  FAILED with the offending package names).
- **Structured content**: `Report::Payload` (schema 1.0) plus an `mcp` object.

Example (trimmed):

```json
{
  "schema_version": "1.0",
  "tool_version": "0.2.0",
  "analysis": {
    "paths": ["lib"],
    "grouping": "namespace",
    "excludes": ["**/vendor/**"],
    "thresholds": { "distance": 0.7, "afferent": 20, "efferent": 20 },
    "fail_above_distance": 0.7
  },
  "overview": {
    "package_count": 4,
    "average_distance": 0.25,
    "packages_above_distance": 0,
    "skipped_file_count": 0,
    "zone_counts": { "pain": 0, "uselessness": 0, "adequate": 4 }
  },
  "packages": [
    {
      "name": "CleanLayers::Domain",
      "type_count": 2,
      "abstract_type_count": 1,
      "afferent_coupling": 2,
      "efferent_coupling": 0,
      "abstractness": 0.5,
      "instability": 0.0,
      "distance": 0.5,
      "zone": "adequate",
      "dependencies": [],
      "dependents": ["CleanLayers::Application", "CleanLayers::Infrastructure"]
    }
  ],
  "ranking": ["CleanLayers::Domain"],
  "skipped_files": [],
  "threshold_statuses": [],
  "mcp": {
    "warnings": [],
    "gate": {
      "configured": true,
      "threshold": 0.7,
      "violated": false,
      "packages_above_distance": []
    }
  }
}
```

**Invariants**: packages are ordered by name; ranking by distance desc, coupling
desc, name asc; skipped files by path; warnings in configuration order; gate
names in ranking order. Identical arguments produce byte-identical structured
content and text.

## Tool 2: `export_report`

**Description (advertised)**: Analyzes the same paths and renders the result as
a terminal summary, JSON, CSV, or self-contained HTML report. Omit `output` to
receive the artifact inline; provide `output` to write it atomically to that
destination and receive the path and byte size. HTML honors `report_title` and
the configuration file's `report.title`.

### Input schema

```json
{
  "type": "object",
  "properties": {
    "paths": {
      "type": "array",
      "description": "Same semantics as analyze_project.",
      "items": { "type": "string", "minLength": 1 },
      "minItems": 1
    },
    "format": {
      "type": "string",
      "description": "Artifact format.",
      "enum": ["summary", "json", "csv", "html"]
    },
    "grouping": {
      "type": "string",
      "enum": ["namespace", "file", "class"],
      "default": "namespace"
    },
    "exclude": {
      "type": "array",
      "items": { "type": "string", "minLength": 1 }
    },
    "config": { "type": "string", "minLength": 1 },
    "threshold_distance": { "type": "number", "minimum": 0, "maximum": 1 },
    "threshold_afferent": { "type": "integer", "minimum": 0 },
    "threshold_efferent": { "type": "integer", "minimum": 0 },
    "fail_above_distance": { "type": "number", "minimum": 0, "maximum": 1 },
    "output": {
      "type": "string",
      "description": "Destination file. Omit (or pass '-') to return the artifact inline instead of writing a file.",
      "minLength": 1
    },
    "report_title": {
      "type": "string",
      "description": "HTML report title. Overrides report.title from the configuration file; ignored by other formats. Empty or blank is an error.",
      "minLength": 1
    }
  },
  "required": ["paths", "format"],
  "additionalProperties": false
}
```

### Responses

**Inline** (`output` omitted or `"-"`):

- Text content: the complete artifact.
- Structured content:

```json
{
  "format": "json",
  "media_type": "application/json",
  "destination": null,
  "byte_size": 2048
}
```

**Written** (`output` is a path):

- Text content: `Wrote <format> report to <destination> (<byte_size> bytes).`
- Structured content:

```json
{
  "format": "html",
  "media_type": "text/html",
  "destination": "tmp/architecture.html",
  "byte_size": 2631403
}
```

**Rules**:
- Artifact bytes are identical to the CLI exporters for the same
  input/configuration (`Summary`, `JsonExporter`, `CsvExporter`, `HtmlExporter`).
- Media types: `text/plain`, `application/json`, `text/csv`, `text/html`.
- Inline HTML can be large (megabytes); callers that cannot accept large
  payloads should pass `output`.
- `report_title` applies only to HTML; other formats ignore it, matching the CLI.
- Missing parent directories are created. An existing destination is replaced
  atomically (no backup); concurrent writes leave a complete artifact and the
  last completed write wins.
- **Guarantee boundary**: only atomic replacement and last-write-wins are
  promised. Permission bits, ownership, and symbolic-link handling are not
  guaranteed; callers must not rely on them.
- `output` is never treated as the process stdout: in stdio mode stdout carries
  protocol frames, so `"-"` means inline in the tool response.

## Error results

Both tools return an MCP error result (`isError: true`) with a text message and
structured error:

```json
{
  "error": {
    "code": "invalid_path",
    "message": "not a Ruby file: README.md (expected a directory or .rb file)"
  }
}
```

| Code | When |
|---|---|
| `invalid_path` | Missing path, non-`.rb` file, or no supplied path contains a Ruby file |
| `invalid_request` | Empty paths, invalid grouping/format/threshold/distance, invalid or missing config file, empty report title, invalid destination |
| `write_error` | Destination cannot be created/written/renamed |
| `internal_error` | Unexpected failure; details are logged to stderr, not returned |

**Minimum message contract**:
- Every error result includes `error.code` and `error.message`.
- The message identifies the offending parameter or path. For enum/range
  errors it states the accepted values or range (for example,
  `grouping must be one of namespace, file, class`).
- `error.parameter` is included whenever the adapter can determine it.
- Protocol-level failures (malformed JSON-RPC, unknown tool, unsupported
  protocol version, schema-invalid arguments) are JSON-RPC errors, not
  `ErrorResult`s, and leave the server available.

**Protocol errors** (outside tool results): malformed JSON-RPC, unknown tool
name, schema-invalid arguments, unsupported protocol version. The server stays
available after every error.

## Parameter semantics summary

| Parameter | Precedence / behavior |
|---|---|
| `paths` | Required; replaces `paths` from the configuration file; relative to the server's working directory or absolute |
| `config` | Explicit file > `.package_metrics.yml` in the working directory > defaults |
| `grouping` | Tool > file > `namespace` |
| `exclude` | Additive to the file's exclusions |
| `threshold_distance` / `threshold_afferent` / `threshold_efferent` | Tool > file; informational only |
| `fail_above_distance` | Tool > file; enables the gate; a tool value also sets `thresholds.distance` (CLI behavior) |
| `format` | Required for exports; no default |
| `output` | Omitted/`"-"` = inline; a path = atomic write |
| `report_title` | Tool > `report.title`; HTML only; blank is an error |

## Determinism and size

- No timestamps, random IDs, or environment-derived absolute paths beyond the
  paths the caller supplied.
- Structured content and text are stable across repeated identical calls.
- The SDK caps request bodies at 4 MiB by default; tool arguments are far below
  that. Response size is not capped by the server; the client's message limit
  applies. Inline HTML for 1,000 packages is roughly 2.6 MB, so callers with
  smaller limits should pass `output`.
