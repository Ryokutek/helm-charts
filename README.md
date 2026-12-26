# helm-charts

Helm charts for Ryokutek applications. Every chart lives under `charts/`, one directory per
chart, versioned independently (SemVer in its `Chart.yaml`).

| Chart            | For |
|------------------|-----|
| `dotnet-backend` | Our .NET services: APIs, workers, bots |
| `react-frontend` | Our React apps, served as static files |
| `app`            | Everything else: a ready-made image, or the address and storage of an app with its own chart |
| `common`         | The templates the three share; not installable |

## Conventions

- **One vocabulary.** The charts use the same setting names, and each offers only the settings its kind of
  app needs. The chart's `values.yaml` documents them, and its schema rejects anything else, so a misspelled
  setting fails with its name.
- **Templates live in `common`.** A chart is a list of what it includes, its defaults, and its schema.
- **Gateway API only.** `address` becomes an `HTTPRoute` on the shared Gateway; there is no Ingress. Apps can
  share an address by naming their `paths`. The namespace must carry the
  `traefik-reverse-proxy/allow-routes: "true"` label.
- **Secrets come from SSM** through External Secrets Operator. No secret values in git.
- **Images in Amazon ECR need no credential.** `dotnet-backend` and `react-frontend` log in by themselves; `app`
  runs public images only.

## Consumption — git source, per-chart tags

ArgoCD consumes charts straight from this public repository as a git source:
`repoURL: https://github.com/Ryokutek/helm-charts`, `path: charts/<chart>`,
`targetRevision: <chart>-<version>`. Releasing a chart change is a version bump in its
`Chart.yaml` plus a matching `<chart>-<version>` git tag (e.g. `dotnet-backend-0.1.0`) on
the commit — one tag per chart, so charts keep versioning independently. No packaging,
no registry, no ArgoCD credential.

## Development

```sh
helm dependency build charts/dotnet-backend
helm lint charts/dotnet-backend --set image=example:1
helm template x charts/dotnet-backend --set image=example:1
```

A change to `common` reaches a chart with that chart's next version and tag.
