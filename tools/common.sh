# shellcheck shell=sh
# Output helpers shared by the dotfiles scripts. Source it; do not run it.

# Color codes for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Functions to print colored output
print_status() {
    printf '%b[INFO]%b %s\n' "${BLUE}" "${NC}" "$1"
}

print_success() {
    printf '%b[-OK-]%b %s\n' "${GREEN}" "${NC}" "$1"
}

print_warning() {
    printf '%b[WARN]%b %s\n' "${YELLOW}" "${NC}" "$1"
}

# Function to check if a command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}
