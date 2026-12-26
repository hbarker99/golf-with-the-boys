package main

import (
	"os/exec"
	"syscall"
)

// No black boxes popping up behind the game.
func hideWindow(command *exec.Cmd) {
	command.SysProcAttr = &syscall.SysProcAttr{HideWindow: true, CreationFlags: 0x08000000}
}
