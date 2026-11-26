{{- define "rest_api.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "rest_api.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- include "rest_api.name" . }}
{{- end }}
{{- end }}

{{- define "rest_api.labels" -}}
app.kubernetes.io/name: {{ include "rest_api.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
helm.sh/chart: {{ .Chart.Name }}-{{ .Chart.Version }}
{{- end }}

{{- define "rest_api.selectorLabels" -}}
app.kubernetes.io/name: {{ include "rest_api.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}
