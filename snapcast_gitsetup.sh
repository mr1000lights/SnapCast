#!/bin/bash
# Run this from your SnapCast project root after creating the Xcode project

# 1. Init git
git init
git branch -M main

# 2. Create .gitignore for Xcode
cat > .gitignore << 'EOF'
# Xcode
*.xcworkspace/xcuserdata/
*.xcodeproj/xcuserdata/
*.xcodeproj/project.xcworkspace/xcuserdata/
DerivedData/
*.pbxuser
*.mode1v3
*.mode2v3
*.perspectivev3
!default.pbxuser
!default.mode1v3
!default.mode2v3
!default.perspectivev3

# Build
build/
*.o
*.d

# CocoaPods (not used but just in case)
Pods/
Podfile.lock

# SPM
.build/
.swiftpm/

# macOS
.DS_Store
*.swp

# API keys / secrets (NEVER commit these)
*.env
Secrets.swift
Config.xcconfig
EOF

# 3. Create initial commit
git add .
git commit -m "feat: Phase 1 — foundation

- PhotoKit permission flow with .readWrite authorization
- PHAsset fetch with date/type predicate (last 60 days)
- MediaAsset, PhotoEvent, ContentPackage models
- Time+GPS event clustering (EventClusterer)
- SwiftUI 4-tab app: Events, Queue, Settings
- EventListView with async thumbnail loading
- ApprovalQueueView stub
- SettingsView with privacy indicators
- Info.plist privacy usage descriptions
- README with full roadmap"

# 4. Push to GitHub
# First create a NEW repo at https://github.com/new  (name: SnapCast, Public)
# Then run:
# git remote add origin https://github.com/YOUR_USERNAME/SnapCast.git
# git push -u origin main

echo ""
echo "✅ Git repo initialized."
echo "👉 Next: create a public repo at github.com/new named 'SnapCast'"
echo "   then run:"
echo "   git remote add origin https://github.com/YOUR_USERNAME/SnapCast.git"
echo "   git push -u origin main"
