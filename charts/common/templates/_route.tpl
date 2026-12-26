{{/* common.route — the app's public address. Apps that share an address each name their paths; the most
     specific path wins. `service` names another chart's Service to point at instead of the app's own. */}}
{{- define "common.route" -}}
{{- with .Values.address -}}
{{- $service := $.Values.service | default (dict "name" $.Release.Name "port" $.Values.port) -}}
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: {{ $.Release.Name }}
spec:
  parentRefs:
    - name: {{ $.Values.global.gateway | default "traefik-reverse-proxy" }}
      namespace: {{ $.Values.global.gateway | default "traefik-reverse-proxy" }}
  hostnames:
    - {{ . }}.{{ required "global.domain is required" $.Values.global.domain }}
  rules:
    - matches:
        {{- range $.Values.paths | default (list "/") }}
        - path:
            type: PathPrefix
            value: {{ . }}
        {{- end }}
      {{- with $.Values.responseHeaders }}
      filters:
        - type: ResponseHeaderModifier
          responseHeaderModifier:
            set:
              {{- range $header, $value := . }}
              - name: {{ $header }}
                value: {{ $value | quote }}
              {{- end }}
      {{- end }}
      backendRefs:
        - name: {{ required "address needs something to point at: set image and port, or service" $service.name }}
          port: {{ int (required "address needs something to point at: set image and port, or service" $service.port) }}
{{- end -}}
{{- end -}}
