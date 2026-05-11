# gitman

`gitman` is a lightweight, interactive Terminal User Interface (TUI) for Git management, written in Bash using `whiptail`. It's designed to streamline common Git workflows like initializing repositories, managing multiple remotes, staging files, and creating pull requests across different Git servers (e.g., GitHub, Gitea).

![gitman menu](https://img.shields.io/badge/UI-whiptail-blue)
![License](https://img.shields.io/badge/license-GPLv3-green)

## ✨ Features

- 🚀 **Quick Push**: Stage all changes, commit, and push in one go.
- 📂 **Selective Push**: Interactively pick specific files to commit and push.
- 📋 **Status Overview**: View current branch status, remotes, and recent commits at a glance.
- 🔀 **Pull Requests**: Create PRs directly from the TUI using `gh` (GitHub) or `tea` (Gitea) CLI tools.
- 🆕 **Smart Init**: Initialize a new local repo and automatically create the remote on your server.
- 🔗 **Easy Linking**: Link an existing local folder to a remote repository.
- 🌐 **Multi-Remote Sync**: Manage and push to multiple git servers/remotes simultaneously.
- 🖥️ **Server Management**: Configure multiple Git servers with ease.
- 🧙 **Setup Wizard**: Get started in seconds with a built-in configuration wizard.

## 📋 Requirements

To use `gitman`, you'll need:

- **Bash** (v4.0+)
- **whiptail** (usually pre-installed on most Linux distributions as part of `newt`)
- **git**
- **Optional CLI Tools** (for PR and repo creation):
  - [gh](https://cli.github.com/) (GitHub CLI)
  - [tea](https://gitea.com/gitea/tea) (Gitea CLI)

## 🚀 Installation

1.  **Clone the repository**:
    ```bash
    git clone https://github.com/Rays-Tech-Services/gitman.git
    cd gitman
    ```

2.  **Make the script executable**:
    ```bash
    chmod +x gitman.sh
    ```

3.  **Optional: Add to your PATH**:
    ```bash
    mkdir -p ~/.local/bin
    ln -s $(pwd)/gitman.sh ~/.local/bin/gitman
    ```
    *(Ensure `~/.local/bin` is in your `$PATH`)*

## 🛠️ Getting Started

Simply run the script:

```bash
./gitman.sh
# or, if linked to PATH:
gitman
```

On the first run, the **Setup Wizard** will guide you through:
1.  Setting your global Git name and email.
2.  Selecting your preferred CLI tool (`gh`, `tea`, or none).
3.  Adding your first Git server.

## 📂 Configuration

Configuration files are stored in `~/.config/gitman/`:
- `config`: General settings (CLI tool, default user).
- `servers`: Configured Git servers and usernames.
- `repos`: (Reserved for future use).

## 🤝 Contributing

Contributions are welcome! Feel free to open an issue or submit a pull request for improvements, bug fixes, or new features.

## 📄 License

This project is licensed under the GPLv3 - see the LICENSE file for details
