# Skyrim Linux Modding Toolkit

A simple shell script to automate setting up native Skyrim modding tools on Linux. Built primarily for **Fluorine**, though it may also work with other mod managers like **Limo**.

> **Note:** This script was created with the help of ChatGPT and manually reviewed and adjusted by me.

## 🧰 Supported Tools

* **BodySlide and Outfit Studio**
* **ReSaver**
* **NifSkope**
* **Pandora Behavior Engine Plus**

*(More tools and features are planned for the future.)*

## 🦾 What does it do?

Automatically handles the setup pipeline for each tool:
1. Clones the required repositories
2. Applies necessary patches
3. Compiles from source
4. Moves each tool into its mod folder
5. Applies proper configuration/settings

**Not implemented yet (Planned):**
* Automatically adding or editing executables in your mod manager.

## 🏃 How to run

Open your terminal, navigate to the directory where you saved the script, and run:

```bash
cd /path/to/your/script
bash 'Skyrim Modding Toolkit Scripts for Linux.sh'
```

## 🤔 Why?

A friend of mine is joining me on a modding project. Even after using Linux for over a year, I still ran into plenty of headaches trying to get BodySlide and Outfit Studio working smoothly through Proton. I decided to compile everything to run natively and put this script together so he would have a good experience using Linux.
