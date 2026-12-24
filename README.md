# OMSCS Notes

Lecture notes for Georgia Tech's Online Master of Science in Computer Science (OMSCS) courses, one folder per course.

## Courses

| Course | Folder |
|---|---|
| CS 6200: Graduate Introduction to Operating Systems (GIOS) | [cs6200-gios](cs6200-gios/) |
| CS 6290: High Performance Computer Architecture (HPCA) | [cs6290-hpca](cs6290-hpca/) |

## PDFs

The PDFs are not stored in the repo. You can build one A4 PDF per notes file into each course's `pdf/` folder:

1. Install [pandoc](https://pandoc.org/installing.html) 3.x and [Typst](https://github.com/typst/typst). On macOS: `brew install pandoc typst`.
2. From the repo root, run:

   ```bash
   scripts/build-pdfs.sh
   ```

   To rebuild one course only, pass its folder, for example `scripts/build-pdfs.sh cs6290-hpca`. To convert a single file, run `scripts/md2pdf.sh cs6290-hpca/11-vliw.md cs6290-hpca/pdf/11-vliw.pdf`.

The first `# ` heading of each file becomes the PDF title. Remote images are downloaded once into `.pdfbuild/img/`. Git ignores both `.pdfbuild/` and the `pdf/` folders. If pandoc is not on your `PATH`, set `PANDOC=/path/to/pandoc`.

## License

The notes are licensed under the [Creative Commons Attribution-NonCommercial-ShareAlike 4.0 International License (CC BY-NC-SA 4.0)](https://creativecommons.org/licenses/by-nc-sa/4.0/). The full text is in [LICENSE](LICENSE).

You may share and adapt them if you give credit, do not use them commercially, and share any derivative under the same license. Each course folder's `CREDITS.md` lists the public notes it draws on.

The notes contain no course project code or solutions.
