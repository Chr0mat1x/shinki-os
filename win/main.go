// SHINKI OS — загрузчик для Windows.
// Находит WSL+Kali или Git Bash и запускает SHINKI OS на Windows.
package main

import (
	"embed"
	"fmt"
	"io/fs"
	"os"
	"os/exec"
	"path/filepath"
	"runtime"
	"strings"
)

//go:embed embed
var scripts embed.FS

const repoURL = "https://github.com/Chr0mat1x/shinki-os.git"

func main() {
	banner()

	target, err := os.UserCacheDir()
	if err != nil {
		target = os.TempDir()
	}
	target = filepath.Join(target, "shinki-os")
	_ = os.MkdirAll(target, 0o755)
	if err := extractScripts(target); err != nil {
		fmt.Println("[x] Не удалось распаковать скрипты:", err)
	}

	// 1) Полноценный путь: WSL + Kali
	if wsl, ok := findExec("wsl.exe"); ok {
		runWSL(wsl)
		return
	}

	// 2) Запасной путь: Git Bash
	if bash := findGitBash(); bash != "" {
		runGitBash(bash, target)
		return
	}

	fmt.Println("[!] На этой Windows нет ни WSL, ни Git Bash.")
	fmt.Println("    Лучший вариант — WSL с Kali:")
	fmt.Println("      PowerShell (от админа) ->  wsl --install -d kali-linux")
	fmt.Println("      перезагрузка ->  запустите shinki-os.exe снова")
	fmt.Println("    Запасной: установите Git for Windows: https://git-scm.com")
	waitKey()
}

func banner() {
	fmt.Print(`
     ███████╗██╗  ██╗██╗███╗   ██╗██╗  ██╗██╗
     ██╔════╝██║  ██║██║████╗  ██║██║ ██╔╝██║
     ███████╗███████║██║██╔██╗ ██║█████╔╝ ██║
     ╚════██║██╔══██║██║██║╚██╗██║██╔═██╗ ██║
     ███████║██║  ██║██║██║ ╚████║██║  ██╗██║
     ╚══════╝╚═╝  ╚═╝╚═╝╚═╝  ╚═══╝╚═╝  ╚═╝╚═╝
                  terminal arsenal
   ===== SHINKI OS — запуск на Windows =====
`)
}

func extractScripts(target string) error {
	return fs.WalkDir(scripts, "embed", func(p string, d fs.DirEntry, err error) error {
		if err != nil {
			return err
		}
		rel := strings.TrimPrefix(p, "embed/")
		if rel == "embed" {
			return nil
		}
		out := filepath.Join(target, filepath.FromSlash(rel))
		if d.IsDir() {
			return os.MkdirAll(out, 0o755)
		}
		data, err := fs.ReadFile(scripts, p)
		if err != nil {
			return err
		}
		return os.WriteFile(out, data, 0o755)
	})
}

func findExec(name string) (string, bool) {
	if runtime.GOOS != "windows" {
		return "", false
	}
	if p, err := exec.LookPath(name); err == nil {
		return p, true
	}
	return "", false
}

func runWSL(wsl string) {
	hasDistro := func() bool {
		out, err := exec.Command(wsl, "-l", "-q").Output()
		if err != nil {
			return false
		}
		s := strings.TrimSpace(string(out))
		return s != "" && !strings.Contains(strings.ToLower(s), "no installed")
	}()
	if !hasDistro {
		fmt.Println("[*] Дистрибутива Linux нет. Устанавливаю Kali Linux...")
		fmt.Println("[*] Если Windows попросит разрешения — подтвердите (админ).")
		fmt.Println("[*] После установки Windows попросит перезагрузиться.")
		fmt.Println("[*] После перезагрузки один раз запустите Kali из меню Пуск,")
		fmt.Println("[*] создайте пользователя и пароль, потом запустите shinki-os.exe ещё раз.")
		c := exec.Command(wsl, "--install", "-d", "kali-linux")
		c.Stdin, c.Stdout, c.Stderr = os.Stdin, os.Stdout, os.Stderr
		_ = c.Run()
		waitKey()
		return
	}
	fmt.Println("[*] WSL найден. Запускаю SHINKI OS внутри Kali (Linux)...")
	script := "if ! command -v git >/dev/null 2>&1; then " +
		"if [ \"$(id -u)\" = 0 ]; then apt-get update -y && apt-get install -y git; " +
		"else sudo apt-get update -y && sudo apt-get install -y git; fi; fi; " +
		"cd ~; if [ -d shinki-os ] && [ -f shinki-os/shinki.sh ]; then cd shinki-os && git pull --ff-only; " +
		"else git clone --depth 1 '" + repoURL + "' shinki-os; fi; " +
		"cd ~/shinki-os; exec bash shinki.sh"
	cmd := exec.Command(wsl, "-e", "bash", "-c", script)
	cmd.Stdin, cmd.Stdout, cmd.Stderr = os.Stdin, os.Stdout, os.Stderr
	_ = cmd.Run()
	fmt.Println("\n[i] SHINKI OS завершена.")
	waitKey()
}

func findGitBash() string {
	dirs := []string{
		filepath.Join(os.Getenv("ProgramFiles"), "Git"),
		filepath.Join(os.Getenv("ProgramFiles(x86)"), "Git"),
		filepath.Join(os.Getenv("LOCALAPPDATA"), "Programs", "Git"),
	}
	for _, d := range dirs {
		for _, b := range []string{"bin/bash.exe", "usr/bin/bash.exe"} {
			p := filepath.Join(d, filepath.FromSlash(b))
			if _, err := os.Stat(p); err == nil {
				return p
			}
		}
	}
	if p, err := exec.LookPath("bash.exe"); err == nil {
		return p
	}
	return ""
}

func runGitBash(bash, target string) {
	fmt.Println("[*] Git Bash найден. Запускаю SHINKI OS (ограниченный набор тулов)...")
	cmd := exec.Command(bash, "shinki.sh")
	cmd.Dir = target
	cmd.Stdin, cmd.Stdout, cmd.Stderr = os.Stdin, os.Stdout, os.Stderr
	_ = cmd.Run()
	fmt.Println("\n[i] SHINKI OS завершена.")
	waitKey()
}

func waitKey() {
	fmt.Print("\n[Enter] — закрыть... ")
	_, _ = fmt.Scanln()
}