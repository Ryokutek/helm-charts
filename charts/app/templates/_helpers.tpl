{{/* app.workloads — every container to run, as YAML: workload name → its settings. */}}
{{- define "app.workloads" -}}
{{- $out := dict -}}
{{- if .Values.components -}}
{{- range $name, $spec := .Values.components -}}
{{- $_ := set $out (printf "%s-%s" $.Release.Name $name) $spec -}}
{{- end -}}
{{- else if .Values.image -}}
{{- $_ := set $out .Release.Name (omit .Values "global" "components" "storage" "backup" "address" "responseHeaders" "service") -}}
{{- end -}}
{{- toYaml $out -}}
{{- end -}}

{{/* app.string — a value as a quoted string, without the 1e+07 form YAML gives large numbers. */}}
{{- define "app.string" -}}
{{- if and (kindIs "float64" .) (eq (float64 (int64 .)) .) -}}{{ int64 . | quote }}{{- else -}}{{ toString . | quote }}{{- end -}}
{{- end -}}

{{/* app.ssmKey — SSM path of a parameter: `name` in the app's own folder, `other-app/name` in another's. */}}
{{- define "app.ssmKey" -}}
{{- $key := ternary .key (printf "%s/%s" .root.Release.Name .key) (contains "/" .key) -}}
{{- printf "/%s/apps/%s" (required "global.environment is required" .root.Values.global.environment) $key -}}
{{- end -}}

{{/* app.secretStore — the store reference every ExternalSecret uses. */}}
{{- define "app.secretStore" -}}
name: {{ .Values.global.secretStore }}
kind: ClusterSecretStore
{{- end -}}

{{/* app.backupPod — the pod settings the backup and restore jobs share. */}}
{{- define "app.backupPod" -}}
restartPolicy: Never
serviceAccountName: {{ .Values.global.backup.serviceAccount }}
automountServiceAccountToken: false
securityContext:
  runAsNonRoot: true
  runAsUser: 1000
  runAsGroup: 1000
  fsGroup: 1000
  seccompProfile:
    type: RuntimeDefault
volumes:
  - name: backup
    emptyDir: {}
  # The cluster has no pod-identity webhook, so the web-identity token is projected by hand.
  - name: aws-token
    projected:
      sources:
        - serviceAccountToken:
            audience: sts.amazonaws.com
            expirationSeconds: 3600
            path: token
{{- end -}}

{{/* app.backupDatabase — connects a job container to the app's own database. */}}
{{- define "app.backupDatabase" -}}
env:
  - name: PGHOST
    value: {{ .Values.global.postgres.host }}
  - name: PGPORT
    value: {{ include "app.string" .Values.global.postgres.port }}
  - name: PGDATABASE
    value: {{ .Release.Name }}
  - name: PGUSER
    value: {{ .Release.Name }}
  - name: PGPASSWORD
    valueFrom:
      secretKeyRef:
        name: {{ .Release.Name }}-env
        key: POSTGRES_PASSWORD
securityContext:
  allowPrivilegeEscalation: false
  capabilities:
    drop: [ALL]
volumeMounts:
  - name: backup
    mountPath: /backup
{{- end -}}

{{/* app.backupStorage — connects a job container to the backups bucket; name/value is one extra variable. */}}
{{- define "app.backupStorage" -}}
{{- $g := .root.Values.global -}}
{{- $bucket := printf "%s-%s-backups" $g.namePrefix $g.environment -}}
env:
  - name: HOME
    value: /tmp
  - name: BUCKET
    value: {{ $bucket }}
  - name: {{ .name }}
    value: {{ .value }}
  - name: AWS_REGION
    value: {{ $g.aws.region }}
  - name: AWS_ROLE_ARN
    value: arn:aws:iam::{{ $g.aws.accountId }}:role/{{ $bucket }}
  - name: AWS_WEB_IDENTITY_TOKEN_FILE
    value: /var/run/secrets/aws/token
securityContext:
  allowPrivilegeEscalation: false
  capabilities:
    drop: [ALL]
volumeMounts:
  - name: backup
    mountPath: /backup
  - name: aws-token
    mountPath: /var/run/secrets/aws
    readOnly: true
{{- end -}}

{{/* app.ecrRegistry — host of the ECR registry the app's images come from; empty when they come from elsewhere. */}}
{{- define "app.ecrRegistry" -}}
{{- $registry := "" -}}
{{- range include "app.workloads" . | fromYaml -}}
{{- $registry = regexFind "^[0-9]{12}\\.dkr\\.ecr\\.[a-z0-9-]+\\.amazonaws\\.com" .image | default $registry -}}
{{- end -}}
{{- $registry -}}
{{- end -}}
