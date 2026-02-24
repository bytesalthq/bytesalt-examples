// Bytesalt CI Integration Example: Jenkins
// 
// Setup Requirements:
// - Docker
// - Jenkins Plugin: "Docker Pipeline"
// - Credential (Secret Text): BYTESALT_CLIENT_ID
// - Credential (Secret Text): BYTESALT_CLIENT_SECRET
// - Credential (Secret Text): GITHUB_TOKEN (Fine-grained Personal Access Token with "Pull requests: Read" scope OR Classic Personal Access Token with "repo" scope. Generate at https://github.com/settings/tokens)
//
pipeline {
    agent {
        docker {
            image 'node:22-slim'
            args '-u root'
            reuseNode true
        }
    }

    environment {
        BYTESALT_CLIENT_ID = credentials('BYTESALT_CLIENT_ID')
        BYTESALT_CLIENT_SECRET = credentials('BYTESALT_CLIENT_SECRET')
        GITHUB_TOKEN = credentials('GITHUB_TOKEN')
    }

    stages {
        stage('Setup') {
            steps {
                // Install curl, git, and jq for metadata fetching, diffing, and JSON parsing
                sh 'apt-get update && apt-get install -y curl git jq'
                sh 'npm install'
            }
        }

        stage('Start App') {
            steps {
                // Run the app in the background
                sh 'npm start &'
                // Wait for the application to be ready
                sh 'npx wait-on http://localhost:3000'
            }
        }

        stage('Install Bytesalt') {
            steps {
                // Install the CLI (default location: /usr/local/bin)
                sh 'curl -fsSL https://bytesalt.com/install | sh'
            }
        }

        stage('Bytesalt Tests') {
            steps {
                script {
                    sh """
                        # Generate dynamic context (separate from checked-in context directory)
                        if [ -z "\$GITHUB_TOKEN" ]; then
                            echo "Error: GITHUB_TOKEN is not set. Please configure it in Jenkins Credentials."
                            exit 1
                        fi

                        if [ -z "\$CHANGE_ID" ]; then
                            echo "Error: No pull request detected (CHANGE_ID is empty)."
                            exit 1
                        fi

                        # Fix "dubious ownership" error in Jenkins docker environment
                        git config --global --add safe.directory "\$WORKSPACE"

                        # Extract owner/repo from git remote
                        REPOS_URL=\$(git remote get-url origin | sed -E "s/.*github.com[:\\\\/](.*)\\\\.git/\\\\1/")
                        echo "REPOS_URL: \${REPOS_URL}"

                        PR_API_URL="https://api.github.com/repos/\${REPOS_URL}/pulls/\$CHANGE_ID"
                        bash ./scripts/fetch_pr_context_github.sh \\
                            --token "\$GITHUB_TOKEN" \\
                            --pr-api-url "\$PR_API_URL"

                        # Execute tests using flags for dynamic context
                        # Note: The default --fail-if policy applies (fails on critical or high severity issues)
                        # Customize with: --fail-if "result.issues.critical > 0" or similar
                        #
                        # The --tunnel flag is required to securely expose the application running on localhost 
                        # inside the Jenkins runner to the Bytesalt platform.
                        bytesalt start "Test only the pull request changes likely to affect the application" \\
                            --context @pull_request_details.txt \\
                            --context @pull_request_changes.diff \\
                            --output type=full,format=pdf,dest=report.pdf \\
                            --output type=full,format=markdown,dest=report.md \\
                            --output type=full,format=json,dest=report.json \\
                            --tunnel
                    """
                }
            }
        }
    }

    post {
        always {
            archiveArtifacts artifacts: 'report.*', fingerprint: true
        }
    }
}
