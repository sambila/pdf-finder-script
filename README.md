# PDF Finder Script

Bash script that searches the current directory and its subdirectories for PDF files and writes a plain text report. The report lists every file with its size and MD5 checksum, plus totals and averages.

## Requirements

- macOS or Linux (Debian-based systems tested)
- Bash 4 or newer
- Standard tools: `find`, `stat`, `sort`, `awk`
- Read access to the directory being scanned

## Usage

```bash
git clone https://github.com/sambila/pdf-finder-script.git
cd pdf-finder-script
chmod +x find_pdfs.sh
./find_pdfs.sh
```

Options:

| Option | Description |
| --- | --- |
| `-o, --output FILE` | Output file, default `pdf_report.txt` |
| `-h, --help` | Show help |
| `-v, --version` | Show version |
| `-q, --quiet` | Suppress progress messages |
| `-d, --debug` | More output for troubleshooting |

Examples:

```bash
# report in another file
./find_pdfs.sh --output documents_report.txt

# quiet, for scripts
./find_pdfs.sh -q -o /tmp/pdf_list.txt

# .pdf, .PDF and .Pdf are all found
./find_pdfs.sh
```

## Output

The report contains a short header (time, start directory, system, script version), one block per file and a summary:

```
PDF FILES REPORT
================
Generated: 2025-07-17T15:20:03+02:00
Start directory: /home/user/documents
System: Linux 5.4.0-74-generic
Script version: 1.2.0

File: presentations/annual_report.pdf
Size: 15.2MB
MD5: 9d1f3e0a4c...
---
File: manuals/user_guide.pdf
Size: 8.7MB
MD5: 30ab8c2f17...
---

SUMMARY
=======
Total PDF files: 2
Total size: 23.9MB
Average size: 11.9MB
Processing time: 2 seconds
```

Files are sorted by size, largest first. Extensions are matched case-insensitively.

## Installation

Copy `find_pdfs.sh` somewhere into your `PATH` and make it executable, or read [INSTALL.md](INSTALL.md) for the longer version.

## Updates

```bash
git pull origin main
chmod +x find_pdfs.sh
```

## Documentation

- [INSTALL.md](INSTALL.md)
- [CHANGELOG.md](CHANGELOG.md)
- [LICENSE](LICENSE)

## Issues and pull requests

Bugs and feature requests go to the issue tracker. Pull requests are fine; please keep them small and run `shellcheck find_pdfs.sh` first.

## License

MIT
