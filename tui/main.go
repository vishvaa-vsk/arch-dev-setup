package main

import (
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"syscall"
	"unsafe"
)

const (
	ansiReset  = "\033[0m"
	ansiBold   = "\033[1m"
	ansiDim    = "\033[2m"
	ansiCyan   = "\033[36m"
	ansiGreen  = "\033[32m"
	ansiYellow = "\033[33m"
	ansiRed    = "\033[31m"
	clearScreen = "\033[2J\033[H"
	hideCursor  = "\033[?25l"
	showCursor  = "\033[?25h"
)

type termios struct {
	Iflag  uint32
	Oflag  uint32
	Cflag  uint32
	Lflag  uint32
	Line   uint8
	Cc     [32]uint8
	Ispeed uint32
	Ospeed uint32
}

const (
	tcgets = 0x5401
	tcsets = 0x5402
	icanon = 0x0002
	echo   = 0x0008
)

func enableRawMode() (*termios, error) {
	var orig termios
	_, _, errno := syscall.Syscall(syscall.SYS_IOCTL, os.Stdin.Fd(), uintptr(tcgets), uintptr(unsafe.Pointer(&orig)))
	if errno != 0 {
		return nil, errno
	}
	raw := orig
	raw.Lflag &^= icanon | echo
	raw.Cc[6] = 1 // VMIN
	raw.Cc[5] = 0 // VTIME
	_, _, errno = syscall.Syscall(syscall.SYS_IOCTL, os.Stdin.Fd(), uintptr(tcsets), uintptr(unsafe.Pointer(&raw)))
	if errno != 0 {
		return nil, errno
	}
	return &orig, nil
}

func restoreTermMode(orig *termios) {
	if orig == nil {
		return
	}
	_, _, _ = syscall.Syscall(syscall.SYS_IOCTL, os.Stdin.Fd(), uintptr(tcsets), uintptr(unsafe.Pointer(orig)))
}

type taskItem struct {
	ID          string
	Title       string
	Description string
	Selected    bool
	HasOptions  bool
	Options     []string
	OptionIdx   int
}

func discoverPlymouthThemes(repoRoot string) []string {
	themes := []string{}
	matches, _ := filepath.Glob(filepath.Join(repoRoot, "system", "plymouth", "*.tar.gz"))
	for _, m := range matches {
		name := strings.TrimSuffix(filepath.Base(m), ".tar.gz")
		name = strings.TrimSuffix(name, "-plymouth")
		themes = append(themes, name)
	}
	if len(themes) == 0 {
		themes = append(themes, "spiderman")
	}
	for _, builtin := range []string{"cachyos", "spinner", "bgrt"} {
		themes = append(themes, builtin)
	}
	return themes
}

func findRepoRoot() string {
	exe, err := os.Executable()
	if err == nil {
		dir := filepath.Dir(exe)
		if _, err := os.Stat(filepath.Join(dir, "setup.sh")); err == nil {
			return dir
		}
		parent := filepath.Dir(dir)
		if _, err := os.Stat(filepath.Join(parent, "setup.sh")); err == nil {
			return parent
		}
	}
	cwd, err := os.Getwd()
	if err == nil {
		if _, err := os.Stat(filepath.Join(cwd, "setup.sh")); err == nil {
			return cwd
		}
		parent := filepath.Dir(cwd)
		if _, err := os.Stat(filepath.Join(parent, "setup.sh")); err == nil {
			return parent
		}
	}
	return "."
}

func render(items []taskItem, cursor int) {
	var b strings.Builder
	b.WriteString(clearScreen)
	b.WriteString(ansiBold + ansiCyan + "  arch-dev-setup" + ansiReset + ansiDim + "  |  Arch / CachyOS Setup TUI" + ansiReset + "\n")
	b.WriteString(ansiDim + "  ------------------------------------------------------------" + ansiReset + "\n\n")

	for i, item := range items {
		pointer := "  "
		titleStyle := ""
		if i == cursor {
			pointer = ansiCyan + "> " + ansiReset
			titleStyle = ansiBold
		}

		check := "[ ]"
		if item.Selected {
			check = ansiGreen + "[x]" + ansiReset
		}

		line := fmt.Sprintf("  %s%s %s%s%s", pointer, check, titleStyle, item.Title, ansiReset)
		if item.HasOptions && len(item.Options) > 0 {
			line += fmt.Sprintf("  %s<%s>%s", ansiYellow, item.Options[item.OptionIdx], ansiReset)
		}
		b.WriteString(line + "\n")
		if i == cursor {
			b.WriteString(fmt.Sprintf("        %s%s%s\n", ansiDim, item.Description, ansiReset))
		}
	}

	b.WriteString("\n" + ansiDim + "  ------------------------------------------------------------" + ansiReset + "\n")
	b.WriteString(ansiDim + "  [up/down/j/k] Move  [space] Toggle  [left/right] Cycle theme  [a] All  [n] None  [enter] Run  [q] Quit" + ansiReset + "\n")
	fmt.Print(b.String())
}

func readKey() string {
	var buf [3]byte
	n, err := os.Stdin.Read(buf[:1])
	if err != nil || n == 0 {
		return ""
	}
	if buf[0] == 27 { // ESC sequence
		n2, _ := os.Stdin.Read(buf[1:3])
		if n2 == 2 && buf[1] == '[' {
			switch buf[2] {
			case 'A':
				return "up"
			case 'B':
				return "down"
			case 'C':
				return "right"
			case 'D':
				return "left"
			}
		}
		return "esc"
	}
	switch buf[0] {
	case ' ':
		return "space"
	case '\r', '\n':
		return "enter"
	case 'q', 'Q', 3:
		return "quit"
	case 'k':
		return "up"
	case 'j':
		return "down"
	case 'h':
		return "left"
	case 'l':
		return "right"
	case '\t':
		return "right"
	case 'a', 'A':
		return "all"
	case 'n', 'N':
		return "none"
	}
	return ""
}

func runCommand(repoRoot, name string, args ...string) error {
	cmd := exec.Command(name, args...)
	cmd.Dir = repoRoot
	cmd.Stdin = os.Stdin
	cmd.Stdout = os.Stdout
	cmd.Stderr = os.Stderr
	return cmd.Run()
}

func executeSelected(repoRoot string, items []taskItem) {
	fmt.Print(clearScreen + showCursor)
	var failed []string

	for _, item := range items {
		if !item.Selected {
			continue
		}
		fmt.Printf("\n%s%s==> Running: %s%s\n", ansiBold, ansiCyan, item.Title, ansiReset)

		var err error
		switch item.ID {
		case "core":
			err = runCommand(repoRoot, "bash", filepath.Join(repoRoot, "setup.sh"), "--only", "core")
		case "vscode":
			err = runCommand(repoRoot, "bash", filepath.Join(repoRoot, "setup.sh"), "--only", "vscode")
		case "dotfiles":
			err = runCommand(repoRoot, "bash", filepath.Join(repoRoot, "setup.sh"), "--only", "dotfiles")
		case "maclock", "hyprlock":
			err = runCommand(repoRoot, "bash", filepath.Join(repoRoot, "setup.sh"), "--only", "maclock")
		case "plymouth":
			theme := item.Options[item.OptionIdx]
			err = runCommand(repoRoot, "bash", filepath.Join(repoRoot, "setup.sh"), "--only", "plymouth", theme)
		case "dux":
			err = runCommand(repoRoot, "sh", "-c", "curl -fsSL https://install.duxlabs.dev | sh")
		case "bluetooth":
			err = runCommand(repoRoot, "bash", filepath.Join(repoRoot, "system", "bluetooth", "install-btusb-fix.sh"))
		case "refind":
			err = runCommand(repoRoot, "bash", filepath.Join(repoRoot, "system", "refind", "configure-refind.sh"))
		case "quickshare":
			err = runCommand(repoRoot, "bash", filepath.Join(repoRoot, "system", "quickshare", "setup-quickshare.sh"))
		}

		if err != nil {
			fmt.Printf("%s[ERROR] %s failed: %v%s\n", ansiRed, item.Title, err, ansiReset)
			failed = append(failed, item.Title)
		} else {
			fmt.Printf("%s[OK] %s completed.%s\n", ansiGreen, item.Title, ansiReset)
		}
	}

	fmt.Println()
	if len(failed) > 0 {
		fmt.Printf("%sCompleted with errors in: %s%s\n", ansiRed, strings.Join(failed, ", "), ansiReset)
	} else {
		fmt.Printf("%sAll selected tasks completed successfully.%s\n", ansiGreen+ansiBold, ansiReset)
	}
}

func main() {
	repoRoot := findRepoRoot()
	plymouthThemes := discoverPlymouthThemes(repoRoot)

	items := []taskItem{
		{
			ID:          "dotfiles",
			Title:       "Dotfiles & Hyprland Configs",
			Description: "Deploy dotfiles, Hyprland binds/configs, Ghostty, Fish, Zsh, Code, and dms configs.",
			Selected:    true,
		},
		{
			ID:          "maclock",
			Title:       "macOS Lockscreen (Quickshell) & TTY1 Autologin",
			Description: "Install Quickshell maclock, SF Pro fonts, wallpaper CLI, and Hyprland TTY1 autologin.",
			Selected:    true,
		},
		{
			ID:          "plymouth",
			Title:       "Plymouth Boot Theme",
			Description: "Install & set Plymouth theme + rebuild initramfs (use left/right to pick theme).",
			Selected:    true,
			HasOptions:  true,
			Options:     plymouthThemes,
			OptionIdx:   0,
		},
		{
			ID:          "dux",
			Title:       "Dux Shell Setup (Interactive TUI)",
			Description: "Launch official Dux Shell installer: curl -fsSL https://install.duxlabs.dev | sh",
			Selected:    false,
		},
		{
			ID:          "bluetooth",
			Title:       "Bluetooth Driver Fix (btusb-patched)",
			Description: "Optional (desktop): build btusb-patched DKMS module + modprobe autosuspend fix.",
			Selected:    false,
		},
		{
			ID:          "refind",
			Title:       "rEFInd Dual-Boot (CachyOS + Windows)",
			Description: "Enable Windows Boot Manager in refind.conf and remove extra tool buttons.",
			Selected:    false,
		},
		{
			ID:          "quickshare",
			Title:       "Packet Quick Share (Android <-> Linux)",
			Description: "Install Packet, autostart, Avahi + Bluetooth, UFW (5353/udp, 9300/tcp), and Thunar action.",
			Selected:    true,
		},
		{
			ID:          "core",
			Title:       "Core Apps & Tools (Minimal)",
			Description: "Python, uv, Go, Zed, Antigravity IDE/CLI, Brave (Chrome paths), Ghostty, ZapFast.",
			Selected:    true,
		},
		{
			ID:          "vscode",
			Title:       "VS Code (Optional, Microsoft Official)",
			Description: "Install official Microsoft Visual Studio Code (visual-studio-code-bin).",
			Selected:    false,
		},
	}

	origTerm, err := enableRawMode()
	if err != nil {
		fmt.Fprintf(os.Stderr, "Failed to enter raw terminal mode: %v\n", err)
		os.Exit(1)
	}
	defer func() {
		restoreTermMode(origTerm)
		fmt.Print(showCursor)
	}()

	fmt.Print(hideCursor)
	cursor := 0

	for {
		render(items, cursor)
		switch readKey() {
		case "up":
			if cursor > 0 {
				cursor--
			}
		case "down":
			if cursor < len(items)-1 {
				cursor++
			}
		case "space":
			items[cursor].Selected = !items[cursor].Selected
		case "left":
			if items[cursor].HasOptions && len(items[cursor].Options) > 0 {
				items[cursor].OptionIdx = (items[cursor].OptionIdx - 1 + len(items[cursor].Options)) % len(items[cursor].Options)
			}
		case "right":
			if items[cursor].HasOptions && len(items[cursor].Options) > 0 {
				items[cursor].OptionIdx = (items[cursor].OptionIdx + 1) % len(items[cursor].Options)
			}
		case "all":
			for i := range items {
				items[i].Selected = true
			}
		case "none":
			for i := range items {
				items[i].Selected = false
			}
		case "enter":
			restoreTermMode(origTerm)
			executeSelected(repoRoot, items)
			return
		case "quit", "esc":
			fmt.Print(clearScreen)
			return
		}
	}
}
