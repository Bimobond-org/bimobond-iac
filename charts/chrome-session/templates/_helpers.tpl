{{- define "cs.labels" -}}
app.kubernetes.io/name: chrome-session
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
helm.sh/chart: {{ .Chart.Name }}-{{ .Chart.Version }}
{{- end }}

{{- define "cs.selector" -}}
app.kubernetes.io/name: chrome-session
app.kubernetes.io/component: {{ . }}
{{- end }}

{{- define "cs.clb" -}}
service.kubernetes.io/tke-existed-lbid: {{ required "clb.id" .Values.clb.id }}
service.kubernetes.io/qcloud-share-existed-lb: "true"
service.cloud.tencent.com/direct-access: "true"
{{- end }}

{{- define "cs.store" -}}
secretStoreRef:
  name: {{ .Values.externalSecrets.storeName }}
  kind: {{ .Values.externalSecrets.storeKind }}
refreshInterval: {{ .Values.externalSecrets.refreshInterval }}
{{- end }}

{{- define "cs.secret" -}}
{{ required "externalSecrets.prefix" .root.Values.externalSecrets.prefix }}-{{ .name }}
{{- end }}

{{- define "cs.sessionPod" -}}
{{- $s := .Values.session -}}
apiVersion: v1
kind: Pod
metadata:
  labels:
    {{- include "cs.selector" "session" | nindent 4 }}
  annotations:
    eks.tke.cloud.tencent.com/security-group-id: {{ required "securityGroups.chrome" .Values.securityGroups.chrome | quote }}
spec:
  restartPolicy: Never
  automountServiceAccountToken: false
  enableServiceLinks: false
  terminationGracePeriodSeconds: 10
  securityContext:
    fsGroup: 1000
  containers:
    - name: chrome
      image: {{ $s.image }}
      env:
        - name: VNC_PW
          valueFrom:
            secretKeyRef:
              name: kasmvnc-__USER__
              key: password
        - name: KASMVNC_AUTO_RECOVER
          value: "false"
        - name: LAUNCH_URL
          value: {{ $s.launchUrl | quote }}
        - name: APP_ARGS
          value: {{ $s.appArgs | quote }}
      ports:
        - name: kasmvnc
          containerPort: {{ .Values.ports.kasmvnc }}
          protocol: TCP
      readinessProbe:
        tcpSocket:
          port: kasmvnc
        periodSeconds: 5
      resources:
        {{- toYaml $s.resources | nindent 8 }}
      volumeMounts:
        - name: shm
          mountPath: /dev/shm
        - name: kasmvnc-config
          mountPath: /etc/kasmvnc/kasmvnc.yaml
          subPath: kasmvnc.yaml
        - name: kasmvnc-tls
          mountPath: /etc/kasmvnc-tls
          readOnly: true
        - name: chrome-policy
          mountPath: /etc/opt/chrome/policies/managed
          readOnly: true
  volumes:
    - name: shm
      emptyDir:
        medium: Memory
        sizeLimit: {{ $s.shmSize }}
    - name: kasmvnc-config
      configMap:
        name: kasmvnc-config
    - name: kasmvnc-tls
      secret:
        secretName: kasmvnc-tls
        defaultMode: 0440
    - name: chrome-policy
      projected:
        sources:
          - configMap:
              name: chrome-policy
          - secret:
              name: chrome-ca-policy
{{- end }}
