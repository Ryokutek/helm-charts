{{/* common.string — a value as a quoted string, without the 1e+07 form YAML gives large numbers. */}}
{{- define "common.string" -}}
{{- if and (kindIs "float64" .) (eq (float64 (int64 .)) .) -}}{{ int64 . | quote }}{{- else -}}{{ toString . | quote }}{{- end -}}
{{- end -}}

{{/* common.ssmKey — SSM path of a parameter: `name` in the app's own folder, `other-app/name` in another's. */}}
{{- define "common.ssmKey" -}}
{{- $key := ternary .key (printf "%s/%s" .root.Release.Name .key) (contains "/" .key) -}}
{{- printf "/%s/apps/%s" (required "global.environment is required" .root.Values.global.environment) $key -}}
{{- end -}}

{{/* common.ecrRegistry — host of the ECR registry the image comes from; empty when it comes from elsewhere. */}}
{{- define "common.ecrRegistry" -}}
{{- regexFind "^[0-9]{12}\\.dkr\\.ecr\\.[a-z0-9-]+\\.amazonaws\\.com" (.Values.image | default "") -}}
{{- end -}}
