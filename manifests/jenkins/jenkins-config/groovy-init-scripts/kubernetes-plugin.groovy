import jenkins.model.*
import org.csanchez.jenkins.plugins.kubernetes.*

def instance = Jenkins.getInstance()

def cloudName = "kubernetes"
def existing = instance.clouds.find { it.name == cloudName }

if (existing == null) {
    def k = new KubernetesCloud(cloudName)
    k.serverUrl = "https://kubernetes.default"
    k.namespace = "jenkins"
    k.jenkinsUrl = "http://jenkins.jenkins:8080"
    k.skipTlsVerify = true
    k.connectTimeout = 0
    k.readTimeout = 0
    k.maxRequestsPerHost = 32

    instance.clouds.add(k)
    instance.save()
    println "Configured Kubernetes cloud '${cloudName}'"
} else {
    println "Kubernetes cloud '${cloudName}' already exists"
}