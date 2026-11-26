# Step-by-Step Guide to Push This Repository to GitHub

Follow these exact steps on your Linux terminal to upload `wallace4x4-mux-vlsi-90nm` to GitHub.

---

## Step 1: Create an Empty Repository on GitHub (Browser)
1. Log in to **https://github.com** and click **`+` -> `New repository`**.
2. **Repository name:** `wallace4x4-mux-vlsi-90nm` (or any name you prefer).
3. **Description:** `High-Speed 4x4 Wallace Tree Multiplier using Multiplexer-Based Full Adder in 90nm CMOS (RTL-to-GDSII, Virtuoso, Assura GDS Verification & Reusable 8x8 IP)`
4. Keep **Public** (or Private), and **DO NOT** check *"Add a README file"*, *".gitignore"*, or *"License"* (this folder already contains `README.md` and `.gitignore`).
5. Click **Create repository**, and copy your repository HTTPS URL:
   - Example: `https://github.com/<your-username>/wallace4x4-mux-vlsi-90nm.git`

---

## Step 2: Configure Git Identity (One-Time Setup)
```bash
git config --global user.name "Your Full Name"
git config --global user.email "your-github-email@example.com"
```

---

## Step 3: Initialize Git, Commit, and Push
```bash
cd ~/wallace4x4-mux-vlsi-90nm
git init
git branch -M main
git add .
git status
git commit -m "Initial commit: 90nm CMOS 4x4 Wallace Multiplier (RTL-to-GDSII, Virtuoso 20T TG-FA, Assura GDS & 8x8 IP)"
git remote add origin https://github.com/<your-username>/wallace4x4-mux-vlsi-90nm.git
git push -u origin main
```

---

## Step 4: Authentication Note (When `git push` Asks for Password)
GitHub does **not** accept your account login password over HTTPS. When prompted for `Password:`, paste a **GitHub Personal Access Token (PAT)**:
1. Go to GitHub -> **Settings** -> **Developer settings** -> **Personal access tokens** -> **Tokens (classic)** -> **Generate new token (classic)**.
2. Check **`repo`** scope -> **Generate token** -> Copy the `ghp_...` token.
3. Paste that token when `git push` asks for `Password`.

---

## Step 5: Verify on GitHub
Refresh your repository page on GitHub — all images (`images/`), schematics, layouts, Innovus floorplan/die views, Genus synthesis charts, scripts, reports, and documentation (`README.md`) will render cleanly.
