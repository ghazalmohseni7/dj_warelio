# 1. Pyinstrument

## 1.1 Introduction

Pyinstrument is a Python profiler that helps identify where an application spends its execution time.

It uses a sampling-based approach to collect execution information and generate a hierarchical report of function calls.

It is particularly useful for:

- Identifying slow functions.
- Analyzing function call hierarchies.
- Finding performance bottlenecks.
- Understanding how execution time is distributed across different parts of the application.
- Investigating expensive operations inside views, serializers, and business logic.

## 1.2 Installation

Install Pyinstrument using pip:

```bash
pip install pyinstrument
```

## 1.3 Django Configuration

Add the Pyinstrument middleware to the `MIDDLEWARE` setting in `settings.py`:

```python
MIDDLEWARE = [
    # Other middleware ...

    "pyinstrument.middleware.ProfilerMiddleware",
]
```

No changes to views, serializers, URL configurations, or API schemas are required.

## 1.4 Profiling Requests

There are two ways to profile Django requests using Pyinstrument.

### Method 1: Profile a Specific Request

After configuring the middleware, restart the Django application.

Append `?profile` to the endpoint URL:

```text
http://localhost:8000/productvs/?profile
```

Pyinstrument generates and displays an HTML profiling report for that request.

This method is useful when profiling individual endpoints manually.

### Method 2: Automatically Save All Profiling Reports

When developing an API, manually modifying endpoint URLs to append `?profile` can be inconvenient, especially when using tools such as Swagger UI.

Pyinstrument provides a configuration option that solves this problem.

Add the following setting to `settings.py`:

```python
PYINSTRUMENT_PROFILE_DIR = "profiles"
```

With this configuration, Pyinstrument automatically:

1. Profiles every incoming Django request.
2. Generates an HTML profiling report for each request.
3. Saves the generated reports in the specified directory.

The reports are saved inside the `profiles` directory relative to the application's working directory.

**This approach allows us to profile API requests directly through Swagger UI without modifying the Swagger configuration, OpenAPI schema, endpoint URLs, views, or serializers.**

Simply execute an endpoint through Swagger UI, and Pyinstrument will automatically generate and save its profiling report.

### Example Project Structure

```text
Warelio/
│
├── profiles/
│   ├── 0.250s_productvs_....html
│   ├── 0.420s_inventoryvs_....html
│   └── 0.180s_suppliervs_....html
│
├── manage.py
├── config/
├── product/
├── inventory/
└── ...
```

Each HTML file contains the profiling information for its corresponding request and can be opened in a browser for further analysis.

**Docker Note:** If Django runs inside Docker Compose, the reports are initially saved inside the Django container's filesystem. To access them directly from the host machine, mount the `profiles` directory as a Docker volume.

## 1.5 Understanding the Results

Pyinstrument generates a hierarchical call tree.

Example:

```text
get_products()
    ├── get_queryset()           0.05s
    ├── serializer.data          0.35s
    │     ├── get_category()     0.20s
    │     └── get_supplier()     0.10s
    └── Response()               0.02s
```

This example suggests that serialization takes a considerable portion of the total execution time.

The next step is to investigate the serializer and its related methods to identify potential bottlenecks.

**Note:** Pyinstrument is a sampling profiler. Its results represent sampled execution activity rather than exact measurements of every function call.

## 1.6 Important Considerations

- Enable profiling only in the development environment.
- Profiling introduces execution overhead.
- Profiling every request can generate many HTML files.
- Profiling reports may contain sensitive request or application information. Do not expose them publicly.
- When running concurrent requests, consider file naming and write-collision behavior.
- Use the same test conditions when comparing profiling results before and after optimization.