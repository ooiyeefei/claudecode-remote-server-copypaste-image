#!/bin/bash

# --- Configuration (REPLACE YOUR DATA HERE) ---
# The local folder where macOS saves new screenshots (Set in Step 1)
SCREENSHOT_DIR="$HOME/Screenshots"
# SSH connection details and remote path
SSH_USER="[YOUR_SSH_USER]"
SSH_HOST="[YOUR_SSH_HOST]"
REMOTE_PATH="[REMOTE_UPLOAD_PATH]"
# Log file location
LOG_FILE="$HOME/screenshot-uploader.log"
# Polling interval in seconds
POLL_INTERVAL=3
# --- End Configuration ---

# Function for logging
log() {
    local level=$1
    local message=$2
    echo "$(date '+%Y-%m-%d %H:%M:%S') [$level] $message" | tee -a "$LOG_FILE"
}

log_info() { log "INFO" "$1"; }
log_success() { log "SUCCESS" "$1"; }
log_error() { log "ERROR" "$1"; }
log_debug() { log "DEBUG" "$1"; }

# Function to handle multi-line log output from rsync
log_debug_multiline() {
    while read -r line; do
        log_debug "$line"
    done
}

# --- Initialization ---
log_info "Upload Destination: ${SSH_USER}@${SSH_HOST}:${REMOTE_PATH}"

# Create local directory if it doesn't exist
mkdir -p "$SCREENSHOT_DIR"

# Ensure the log file exists and is writable
touch "$LOG_FILE"

# Check and prepare remote directory
log_info "Checking remote directory..."
ssh "${SSH_USER}@${SSH_HOST}" "mkdir -p ${REMOTE_PATH}"
if [ $? -ne 0 ]; then
    log_error "Failed to connect or create remote directory. Exiting."
    exit 1
fi
log_success "Remote directory ready: ${REMOTE_PATH}"

log_info "Screenshot Uploader Started (Polling loop initiating...)"
# --- Main Polling Loop ---
while true; do
    # Find files matching the standard macOS screenshot name pattern
    find "$SCREENSHOT_DIR" -maxdepth 1 -type f -name 'Screenshot *at *.png' | while read -r file; do
        log_debug "File Found by FIND: $(basename "$file")"
        
        filename=$(basename "$file")

        # Step 3: Check if the file is new/ready (older than 2 seconds)
        file_age_seconds=$(($(date +%s) - $(stat -f "%m" "$file")))

        if [ "$file_age_seconds" -lt 2 ]; then
            log_debug "File is less than 2 seconds old, skipping to ensure writing is complete: $filename"
            continue
        fi

        log_info "📸 [STEP 3] New screenshot detected and matched: $filename"
        log_info "🚀 [STEP 4] Attempting upload to server..."

        # Perform the upload using rsync
        rsync -a "$file" "${SSH_USER}@${SSH_HOST}:${REMOTE_PATH}" 2>&1 | log_debug_multiline
        rsync_exit_code=$?

        # Check for rsync success
        if [ $rsync_exit_code -eq 0 ]; then
            
            log_debug "Preparing to copy path: ${REMOTE_PATH}/${filename}"
            
            # FIX 1: Use reattach-to-user-namespace for pbcopy (for background scripts)
            echo "${REMOTE_PATH}/${filename}" | reattach-to-user-namespace pbcopy
            
            if [ $? -eq 0 ]; then
                log_success "✅ [SUCCESS] Path copied to clipboard."
            else
                log_error "❌ [ERROR] pbcopy failed. Did you install 'reattach-to-user-namespace'?"
            fi

            log_success "✅ [SUCCESS] Upload successful: ${REMOTE_PATH}/${filename}"
            
            # FIX 2: DELETE THE LOCAL FILE (Critical to stop endless reprocessing)
            rm -f "$file"
            log_debug "🗑️ [CLEANUP] Deleted local file: $file"

            # FIX 3: Use reattach-to-user-namespace for osascript (for notifications)
            reattach-to-user-namespace osascript -e "display notification \"${filename}\" with title \"Screenshot Uploaded\" subtitle \"Path Copied to Clipboard\"" &>/dev/null
            log_debug "Notification command executed."
        else
            log_error "❌ [ERROR] Upload failed for $filename. rsync exit code: $rsync_exit_code"
        fi
        
        echo "--------------------------------------------------------"
    done

    sleep "$POLL_INTERVAL"
done