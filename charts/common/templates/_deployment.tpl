{{/* common.deployment — the app's container. A chart offers only the settings its values.yaml lists. */}}
{{- define "common.deployment" -}}
{{- $app := .Values -}}
{{- $name := .Release.Name -}}
apiVersion: apps/v1
kind: Deployment
metadata:
  name: {{ $name }}
  labels:
    app: {{ $name }}
spec:
  replicas: {{ if hasKey $app "replicas" }}{{ int $app.replicas }}{{ else }}1{{ end }}
  strategy:
    type: {{ $app.strategy | default "Recreate" }}
  selector:
    matchLabels:
      app: {{ $name }}
  template:
    metadata:
      labels:
        app: {{ $name }}
      {{- with $app.files }}
      annotations:
        checksum/files: {{ toYaml . | sha256sum }}
      {{- end }}
    spec:
      automountServiceAccountToken: false
      terminationGracePeriodSeconds: {{ int ($app.terminationGracePeriodSeconds | default 30) }}
      {{- if include "common.ecrRegistry" . }}
      imagePullSecrets:
        - name: {{ $name }}-registry
      {{- end }}
      {{- if $app.runAs }}
      securityContext:
        runAsNonRoot: true
        runAsUser: {{ int $app.runAs }}
        runAsGroup: {{ int $app.runAs }}
        {{- with $app.groups }}
        supplementalGroups:
          {{- range . }}
          - {{ int . }}
          {{- end }}
        {{- end }}
        seccompProfile:
          type: RuntimeDefault
      {{- end }}
      containers:
        - name: {{ $name }}
          image: {{ required "image is required" $app.image }}
          {{- if $app.runAs }}
          securityContext:
            allowPrivilegeEscalation: false
            capabilities:
              drop: [ALL]
          {{- end }}
          {{- if or $app.secrets $app.env }}
          env:
            # Secrets come first, so the plain values below can refer to them as $(NAME).
            {{- range $key, $_ := $app.secrets }}
            - name: {{ $key }}
              valueFrom:
                secretKeyRef:
                  name: {{ $name }}-env
                  key: {{ $key }}
            {{- end }}
            {{- range $key, $value := $app.env }}
            - name: {{ $key }}
              value: {{ include "common.string" $value }}
            {{- end }}
          {{- end }}
          {{- $health := $app.health | default dict }}
          ports:
            - name: http
              containerPort: {{ int (required "port is required" $app.port) }}
          # Allows a slow first start (5 minutes) before the liveness check takes over.
          startupProbe:
            tcpSocket:
              port: http
            periodSeconds: 5
            failureThreshold: 60
          livenessProbe:
            {{- if $health.live }}
            httpGet:
              path: {{ $health.live }}
              port: http
            {{- else }}
            tcpSocket:
              port: http
            {{- end }}
            periodSeconds: 30
            timeoutSeconds: 5
          readinessProbe:
            {{- if $health.ready }}
            httpGet:
              path: {{ $health.ready }}
              port: http
            {{- else }}
            tcpSocket:
              port: http
            {{- end }}
            periodSeconds: 10
            timeoutSeconds: 5
          {{- with $app.resources }}
          resources:
            {{- toYaml . | nindent 12 }}
          {{- end }}
          {{- if or $app.folders $app.files }}
          volumeMounts:
            {{- range $i, $path := keys ($app.folders | default dict) | sortAlpha }}
            {{- $folder := get $app.folders $path }}
            - name: folder-{{ $i }}
              mountPath: {{ $path }}
              {{- if and (kindIs "map" $folder) $folder.readOnly }}
              readOnly: true
              {{- end }}
            {{- end }}
            {{- range $i, $path := keys ($app.files | default dict) | sortAlpha }}
            - name: files
              mountPath: {{ $path }}
              subPath: file-{{ $i }}
              readOnly: true
            {{- end }}
          {{- end }}
      {{- if or $app.folders $app.files }}
      volumes:
        {{- range $i, $path := keys ($app.folders | default dict) | sortAlpha }}
        {{- $folder := get $app.folders $path }}
        - name: folder-{{ $i }}
          hostPath:
            path: {{ if kindIs "map" $folder }}{{ $folder.path }}{{ else }}{{ $folder }}{{ end }}
            type: Directory
        {{- end }}
        {{- if $app.files }}
        - name: files
          configMap:
            name: {{ $name }}-files
        {{- end }}
      {{- end }}
{{- end -}}

{{/* common.service — the app's address inside the cluster. */}}
{{- define "common.service" -}}
apiVersion: v1
kind: Service
metadata:
  name: {{ .Release.Name }}
  labels:
    app: {{ .Release.Name }}
spec:
  selector:
    app: {{ .Release.Name }}
  ports:
    - name: http
      port: {{ int .Values.port }}
      targetPort: http
{{- end -}}
