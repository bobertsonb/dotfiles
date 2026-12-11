#!/bin/bash

# Install opencode-ai globally
npm install -g opencode-ai

# Ensure both 'opencode' and 'opencode-ai' work in bash/zsh
echo 'alias opencode="opencode-ai"' >> ~/.bashrc
echo 'alias opencode="opencode-ai"' >> ~/.zshrc 2>/dev/null || true
