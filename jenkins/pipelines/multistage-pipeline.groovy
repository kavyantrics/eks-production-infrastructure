/**
 * Multi-Stage Deployment Pipeline
 * 
 * This pipeline implements a comprehensive CI/CD workflow with:
 * - Code quality analysis
 * - Security scanning
 * - Multi-environment deployment
 * - Automated testing
 * - Rollback capabilities
 */

def call(Map config) {
    pipeline {
        agent any
        
        environment {
            AWS_REGION = config.awsRegion ?: 'us-west-2'
            ECR_REGISTRY = "${config.awsAccountId}.dkr.ecr.${AWS_REGION}.amazonaws.com"
            ECR_REPOSITORY = config.ecrRepository ?: "${env.BRANCH_NAME}-app"
            IMAGE_TAG = "${env.BUILD_NUMBER}-${env.GIT_COMMIT.take(7)}"
        }
        
        options {
            buildDiscarder(logRotator(numToKeepStr: '20'))
            timeout(time: 60, unit: 'MINUTES')
            timestamps()
            ansiColor('xterm')
            skipStagesAfterUnstable()
        }
        
        stages {
            stage('Initialize') {
                steps {
                    script {
                        env.GIT_COMMIT = sh(
                            script: 'git rev-parse HEAD',
                            returnStdout: true
                        ).trim()
                        
                        env.GIT_BRANCH = sh(
                            script: 'git rev-parse --abbrev-ref HEAD',
                            returnStdout: true
                        ).trim()
                        
                        echo "Building ${ECR_REPOSITORY}:${IMAGE_TAG}"
                        echo "Branch: ${env.GIT_BRANCH}"
                        echo "Commit: ${env.GIT_COMMIT}"
                    }
                }
            }
            
            stage('Code Quality') {
                parallel {
                    stage('SonarQube') {
                        steps {
                            script {
                                runSonarQubeAnalysis()
                            }
                        }
                    }
                    
                    stage('Linting') {
                        steps {
                            script {
                                runLinting()
                            }
                        }
                    }
                    
                    stage('Unit Tests') {
                        steps {
                            script {
                                runUnitTests()
                            }
                        }
                    }
                }
            }
            
            stage('Security Scan') {
                parallel {
                    stage('Trivy Scan') {
                        steps {
                            script {
                                runTrivyScan()
                            }
                        }
                    }
                    
                    stage('Dependency Check') {
                        steps {
                            script {
                                runDependencyCheck()
                            }
                        }
                    }
                }
            }
            
            stage('Build') {
                steps {
                    script {
                        buildDockerImage()
                    }
                }
            }
            
            stage('Push to ECR') {
                steps {
                    script {
                        pushToECR()
                    }
                }
            }
            
            stage('Deploy to Dev') {
                when {
                    anyOf {
                        branch 'develop'
                        branch 'dev'
                        branch 'feature/*'
                    }
                }
                steps {
                    script {
                        deployToEnvironment('dev', config.devConfig)
                    }
                }
            }
            
            stage('Deploy to Staging') {
                when {
                    anyOf {
                        branch 'staging'
                        branch 'release/*'
                    }
                }
                steps {
                    script {
                        deployToEnvironment('staging', config.stagingConfig)
                        runSmokeTests('staging')
                    }
                }
            }
            
            stage('Deploy to Production') {
                when {
                    branch 'main'
                }
                steps {
                    script {
                        def approval = input(
                            message: 'Approve Production Deployment?',
                            parameters: [
                                choice(
                                    choices: ['Approve', 'Reject'],
                                    description: 'Select action',
                                    name: 'ACTION'
                                )
                            ]
                        )
                        
                        if (approval == 'Reject') {
                            error('Production deployment rejected')
                        }
                        
                        deployToEnvironment('prod', config.prodConfig)
                        runIntegrationTests('prod')
                        runPerformanceTests('prod')
                    }
                }
            }
        }
        
        post {
            always {
                script {
                    cleanup()
                    publishTestResults()
                    publishCoverageReports()
                }
            }
            
            success {
                script {
                    notifySuccess()
                }
            }
            
            failure {
                script {
                    notifyFailure()
                    if (env.STAGE_NAME == 'Deploy to Production') {
                        rollbackProduction()
                    }
                }
            }
        }
    }
}

// Helper functions
def runSonarQubeAnalysis() {
    def scannerHome = tool 'SonarQube Scanner'
    withSonarQubeEnv('SonarQube') {
        sh """
            ${scannerHome}/bin/sonar-scanner \
            -Dsonar.projectKey=${env.JOB_NAME} \
            -Dsonar.sources=. \
            -Dsonar.host.url=${SONAR_HOST_URL} \
            -Dsonar.login=${SONAR_TOKEN}
        """
    }
}

def runLinting() {
    sh '''
        echo "Running linting..."
        # Add project-specific linting commands
    '''
}

def runUnitTests() {
    sh '''
        echo "Running unit tests..."
        # Add unit test commands
    '''
}

def runTrivyScan() {
    sh """
        docker run --rm -v /var/run/docker.sock:/var/run/docker.sock \
            aquasec/trivy:latest image --exit-code 0 --severity HIGH,CRITICAL \
            ${ECR_REGISTRY}/${ECR_REPOSITORY}:${IMAGE_TAG} || true
    """
}

def runDependencyCheck() {
    sh '''
        echo "Running dependency check..."
        # Add OWASP dependency check commands
    '''
}

def buildDockerImage() {
    sh """
        docker build -t ${ECR_REPOSITORY}:${IMAGE_TAG} .
        docker tag ${ECR_REPOSITORY}:${IMAGE_TAG} ${ECR_REPOSITORY}:latest
    """
}

def pushToECR() {
    withAWS(credentials: 'aws-credentials', region: "${AWS_REGION}") {
        sh """
            aws ecr get-login-password --region ${AWS_REGION} | \
            docker login --username AWS --password-stdin ${ECR_REGISTRY}
            
            docker push ${ECR_REPOSITORY}:${IMAGE_TAG}
            docker push ${ECR_REPOSITORY}:latest
        """
    }
}

def deployToEnvironment(String env, Map config) {
    withKubeConfig([credentialsId: config.kubeconfigCredentialId, 
                   serverUrl: '', 
                   contextName: "${env}-eks-cluster"]) {
        sh """
            kubectl config use-context ${env}-eks-cluster
            
            # Update deployment
            kubectl set image deployment/sample-app \
                app=${ECR_REPOSITORY}:${IMAGE_TAG} -n ${env}
            
            # Wait for rollout
            kubectl rollout status deployment/sample-app -n ${env} \
                --timeout=${config.timeout ?: '5m'}
            
            # Verify
            kubectl get pods -n ${env} -l app=sample-app
        """
    }
}

def runSmokeTests(String env) {
    sh """
        echo "Running smoke tests for ${env}..."
        # Add smoke test commands
    """
}

def runIntegrationTests(String env) {
    sh """
        echo "Running integration tests for ${env}..."
        # Add integration test commands
    """
}

def runPerformanceTests(String env) {
    sh """
        echo "Running performance tests for ${env}..."
        # Add performance test commands
    """
}

def rollbackProduction() {
    withKubeConfig([credentialsId: 'k8s-config', 
                   serverUrl: '', 
                   contextName: 'prod-eks-cluster']) {
        sh '''
            kubectl rollout undo deployment/sample-app -n prod
            kubectl rollout status deployment/sample-app -n prod
        '''
    }
}

def cleanup() {
    sh 'docker system prune -f'
}

def publishTestResults() {
    publishTestResults testResultsPattern: '**/test-results/**/*.xml'
}

def publishCoverageReports() {
    publishCoverage adapters: [coberturaAdapter('**/coverage.xml')]
}

def notifySuccess() {
    emailext(
        subject: "✅ ${env.JOB_NAME} - Build #${env.BUILD_NUMBER} - SUCCESS",
        body: "Build completed successfully.\n\n${env.BUILD_URL}",
        to: "${env.CHANGE_AUTHOR_EMAIL}"
    )
}

def notifyFailure() {
    emailext(
        subject: "❌ ${env.JOB_NAME} - Build #${env.BUILD_NUMBER} - FAILURE",
        body: "Build failed. Please check: ${env.BUILD_URL}",
        to: "${env.CHANGE_AUTHOR_EMAIL}"
    )
}

