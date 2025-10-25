# Automated Screenshot Uploader for Remote Claude (macOS)

[Blog posted](https://medium.com/@ooi_yee_fei/automated-screenshot-uploader-for-remote-claude-macos-e437a8810277) 

## Things to note:
Performance and Latency: The script is optimized for reliability, resulting in a slight delay:

1. Screenshot Save Time: Depending on your local Mac's hardware and workload, the screenshot takes 1–2 seconds to finish saving to the local folder. The script's 2-second age check is designed to wait for this completion.
Polling Delay: The script checks for new files every 3 seconds (POLL_INTERVAL=3).
This means from the moment you take the screenshot to the moment the remote path is copied, it typically takes 3 to 5 seconds. This trade-off ensures the file is fully written and transferred reliably.

2. Local Cleanup is Automatic: To prevent your local ~/Screenshots folder from filling up and to prevent the script from repeatedly uploading the same file, the script includes a critical line: it deletes the local file immediately after a successful upload. Your local screenshot folder will remain empty.
3. Critical Implementation Tweak: The final script uses a simple Polling Loop (while true; do find…) rather than the instantaneous Event-Driven (fswatch) approach often found in similar scripts. This choice was made because:
The polling approach is superior for reliability and maintenance as a long-running, self-correcting background process.
During troubleshooting, found that the single most critical fix was the successful implementation of the reattach-to-user-namespace utility, which is necessary to enable both the clipboard copy (pbcopy) and desktop notification (osascript) when the script runs in the background.

4. Screenshot Name Pattern: The script detects files based on the macOS default screenshot name pattern (e.g., 'Screenshot 2025–10–25 at 12.43.59 AM.png'). If you have previously customized your macOS screenshot naming convention or using different system, you must update the find command in the script to match your specific file pattern.

## Prerequisites
Ensure you have the following installed and configured:
A Remote Server: SSH-accessible server where your Claude environment runs.

Placeholder Data:
```
Remote SSH User: [YOUR_SSH_USER] 
Remote Host: [YOUR_SSH_HOST] 
Remote Upload Path: [REMOTE_UPLOAD_PATH] (e.g., /tmp/screenshots/)
```

2. SSH Key Authentication: Your local Mac able to connect to the remote host without a password. Or set up ssh key gen accordingly.
3. macOS Tooling:
- Homebrew installed.
- Install the background utility for clipboard access

`brew install reattach-to-user-namespace`

### Step 1: Configure macOS Screenshot Location
We must direct macOS to save screenshots to a specific folder that our script will monitor.
1. Create the target directory: `mkdir -p ~/Screenshots` 
2. Set the macOS default save location: `defaults write com.apple.screencapture location ~/Screenshots
killall SystemUIServer`

Note: This is the directory the script will monitor.

### Step 2: Create the Uploader Script
The script constantly runs in the background, checking the ~/Screenshots folder every few seconds.
1. Create the script directory and file:
```
mkdir -p ~/scripts
vi ~/scripts/screenshot_uploader.sh
```

2. Paste the full working code below into the file. Crucially, replace the [PLACEHOLDER] values in the Configuration section.
Make the script executable: `chmod +x ~/scripts/screenshot_uploader.sh` 
Full Working Script in (./scripts/screenshot_uploader.sh)

### Step 3: Deployment Options
You have two main ways to run this script persistently in the background. The LaunchAgent method is generally more reliable.

#### Option A: Manual Background Start (For Testing)
This method is the simplest for testing, but the script will stop if you close the terminal session or reboot.

This method is the simplest for testing, but the script will stop if you close the terminal session or reboot.
Run the script in the background: `~/scripts/screenshot_uploader.sh &` 
Monitor the log and test: Open a new tab and check the log file. Take a test screenshot (`Cmd + Shift + 4`). Note: `Cmd + 4` won't work, need to store as file in local folder with `Cmd + Shift + 4`

`tail -f ~/screenshot-uploader.log`

#### Option B: Using a LaunchAgent (Recommended for Autostart)
LaunchAgents are the official macOS way to run scripts automatically upon login and ensure they restart if they crash.

Create the LaunchAgent definition file: `vi ~/Library/LaunchAgents/com.[YOUR_USER_NAME].screenshotuploader.plist`
Note: Replace [YOUR_USER_NAME] with your actual, lowercase system username

Paste the content in `scripts/screenshotuploader.plist` into the file. Replace all instances of [YOUR_USER_NAME] with your actual username.

Load the LaunchAgent: `launchctl load ~/Library/LaunchAgents/com.[YOUR_USER_NAME].screenshotuploader.plist`
The script is now running and will autostart on every login.