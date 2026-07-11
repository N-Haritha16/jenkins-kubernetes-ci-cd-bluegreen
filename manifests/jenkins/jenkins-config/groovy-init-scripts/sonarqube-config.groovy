import hudson.plugins.sonar.*
import hudson.plugins.sonar.model.*
import hudson.plugins.sonar.utils.*
import jenkins.model.*

def instance = Jenkins.getInstance()

def descriptor = instance.getDescriptor(hudson.plugins.sonar.SonarPublisher.class)
def installations = descriptor.getInstallations() as List

def name = "SonarQube"
def serverUrl = "http://sonar-qube.jenkins:9000"
def credentialsId = "sonarqube-token"  // create this in Jenkins UI or via JCasC

def existing = installations.find { it.name == name }

if (existing == null) {
    def sonarInstallation = new SonarInstallation(
        name,
        serverUrl,
        credentialsId,
        null,
        null,
        null,
        null
    )

    installations.add(sonarInstallation)
    descriptor.setInstallations(installations.toArray(new SonarInstallation[installations.size()]))
    descriptor.save()

    println "Configured SonarQube server '${name}' at ${serverUrl}"
} else {
    println "SonarQube server '${name}' already configured"
}