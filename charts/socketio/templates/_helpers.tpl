{{- define "socketio.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "socketio.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- include "socketio.name" . }}
{{- end }}
{{- end }}

{{- define "socketio.labels" -}}
app.kubernetes.io/name: {{ include "socketio.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
helm.sh/chart: {{ .Chart.Name }}-{{ .Chart.Version }}
{{- end }}

{{- define "socketio.selectorLabels" -}}
app.kubernetes.io/name: {{ include "socketio.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}
