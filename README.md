<p align="center">
  <a href="https://scrapfly.io/blog/posts/how-to-scrape-zoro-dot-com"><picture>
    <source media="(prefers-color-scheme: dark)" srcset="./assets/cover-orbweb-night.svg">
    <img src="./assets/cover-orbweb-day.svg" alt="Zoro Scraper for Python. Products and catalog search." width="100%">
  </picture></a>
</p>

# Zoro Scraper for Python

Use `scrape_search_listing` with a product name or part number. Pass selected item URLs to `scrape_product` for details.

[Extracted fields](#extracted-fields) · [Guide](https://scrapfly.io/blog/posts/how-to-scrape-zoro-dot-com) · [Python SDK](https://github.com/scrapfly/python-scrapfly) · [Live tests](https://github.com/scrapfly/scrapfly-scrapers/blob/ci-status/status/zoro-scraper.md)

## Choose a function

With Python 3.12 or later, run `python preview.py` to list the inputs without an API key. See [zoro.py](zoro.py) for types and default values.

| Function | Required inputs | Optional inputs |
|---|---|---|
| `scrape_product` | `urls` | None |
| `scrape_search_listing` | `query` | `max_pages`, `scrape_all_pages`, `sort_by`, `sort_order`, `filters` |

## Run a request

Install [Poetry](https://python-poetry.org/) and set `SCRAPFLY_KEY` in your shell using your [dashboard key](https://scrapfly.io/dashboard). Replace the uppercase values with your own inputs. The last argument is a JSON object.

```sh
poetry install --no-root
poetry run python run.py scrape_search_listing '{"query": "QUERY", "max_pages": 1}'
```

The command prints JSON to standard output. Add `> result.json` to save it. A single call can fetch multiple pages and use [API credits](https://scrapfly.io/pricing). Only request data you have permission to access.

If the command reports a missing argument, check the required inputs above. To test the launcher without sending requests, run `python -m unittest -v test_preview`.

## Extracted fields

Each JSON Schema lists common fields. A page may omit some of them.

### `scrape_search_listing`

```json
{
  "type": "object",
  "properties": {
    "total_pages": {"type": "integer"},
    "total_results": {"type": "integer"},
    "products": {
      "type": "array",
      "items": {
        "type": "object",
        "properties": {
          "title": {"type": "string"},
          "brand": {"type": ["string", "null"]},
          "price": {"type": ["number", "null"]},
          "zoroNo": {"type": "string"},
          "mfrNo": {"type": ["string", "null"]},
          "slug": {"type": "string"},
          "salesStatus": {"type": ["string", "null"]}
        }
      }
    }
  }
}
```

<details>
<summary><code>scrape_product</code> · sku, mpn, name, brand</summary>

```json
{
  "type": "array",
  "items": {
    "type": "object",
    "properties": {
      "sku": {"type": "string"},
      "mpn": {"type": "string"},
      "name": {"type": "string"},
      "brand": {"type": "string"},
      "description": {"type": "string"},
      "price": {"type": "string"},
      "currency": {"type": "string"},
      "availability": {"type": "string"},
      "url": {"type": "string"},
      "specifications": {"type": "object"},
      "images": {"type": "array", "items": {"type": "string"}},
      "rating": {"type": ["number", "null"]},
      "review_count": {"type": "integer"},
      "reviews": {
        "type": "array",
        "items": {
          "type": "object",
          "properties": {
            "review_id": {"type": "integer"},
            "rating": {"type": ["integer", "null"]},
            "headline": {"type": "string"},
            "comments": {"type": "string"},
            "nickname": {"type": "string"},
            "location": {"type": "string"},
            "created_date": {"type": "string"},
            "is_verified_buyer": {"type": "boolean"},
            "helpful_votes": {"type": "integer"},
            "media_count": {"type": "integer"}
          }
        }
      }
    }
  }
}
```

</details>

## Source

The scraper lives in [the Python collection](https://github.com/scrapfly/scrapfly-scrapers/tree/main/zoro-scraper). This repository adds a single-function launcher and offline tests. [UPSTREAM](UPSTREAM) records the source revision.

[Report a parser issue](https://github.com/scrapfly/scrapfly-scrapers/issues/new) · [License](LICENSE)
