{{/* common.secrets — the app's environment secrets, read from SSM. */}}
{{- define "common.secrets" -}}
{{- with .Values.secrets -}}
apiVersion: external-secrets.io/v1
kind: ExternalSecret
metadata:
  name: {{ $.Release.Name }}-env
spec:
  refreshInterval: 1h
  secretStoreRef:
    name: {{ $.Values.global.secretStore | default "aws-ssm" }}
    kind: ClusterSecretStore
  target:
    name: {{ $.Release.Name }}-env
  data:
    {{- range $key, $param := . }}
    - secretKey: {{ $key }}
      remoteRef:
        key: {{ include "common.ssmKey" (dict "root" $ "key" $param) }}
    {{- end }}
{{- end -}}
{{- end -}}

{{/* common.registry — a login for an image in Amazon ECR that renews itself; nothing for other images. */}}
{{- define "common.registry" -}}
{{- $g := .Values.global -}}
{{- $name := printf "%s-image-pull" .Release.Name -}}
{{- $auths := `'{"auths":{"%s":{"username":"%s","password":"%s"}}}'` -}}
{{- with include "common.ecrRegistry" . -}}
# The pull role in AWS trusts any ServiceAccount named *-image-pull.
apiVersion: v1
kind: ServiceAccount
metadata:
  name: {{ $name }}
  annotations:
    eks.amazonaws.com/role-arn: arn:aws:iam::{{ $g.aws.accountId }}:role/{{ $g.namePrefix }}-{{ $g.environment }}-image-pull
automountServiceAccountToken: false
---
apiVersion: generators.external-secrets.io/v1alpha1
kind: ECRAuthorizationToken
metadata:
  name: {{ $name }}
spec:
  region: {{ $g.aws.region }}
  auth:
    jwt:
      serviceAccountRef:
        name: {{ $name }}
---
apiVersion: external-secrets.io/v1
kind: ExternalSecret
metadata:
  name: {{ $.Release.Name }}-registry
spec:
  # A login lasts 12 hours, so one failed refresh still leaves time for the next.
  refreshInterval: 4h
  target:
    name: {{ $.Release.Name }}-registry
    template:
      type: kubernetes.io/dockerconfigjson
      data:
        .dockerconfigjson: {{ printf $auths . "{{ .username }}" "{{ .password }}" }}
  dataFrom:
    - sourceRef:
        generatorRef:
          apiVersion: generators.external-secrets.io/v1alpha1
          kind: ECRAuthorizationToken
          name: {{ $name }}
{{- end -}}
{{- end -}}
