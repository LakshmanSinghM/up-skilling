# Java 8–25 Revision Notes

A developer's revision handbook for Java features from Java 8 to Java 25.  
Designed for quick revision, interview preparation, and staying current with modern Java.

> **LTS Versions:** Java 8 · Java 11 · Java 17 · Java 21 · Java 25

---

## Version Index

| Version | Release | Type | Key Theme |
|---------|---------|------|-----------|
| [Java 8](java-8.md) | Mar 2014 | LTS | Lambdas, Streams, Optional, Date/Time API |
| [Java 9](java-9.md) | Sep 2017 | Feature | Module System, JShell, Collection factories |
| [Java 10](java-10.md) | Mar 2018 | Feature | `var`, Application CDS |
| [Java 11](java-11.md) | Sep 2018 | LTS | HTTP Client, String methods, single-file programs |
| [Java 12](java-12.md) | Mar 2019 | Feature | Switch expressions (preview), Teeing Collector |
| [Java 13](java-13.md) | Sep 2019 | Feature | Text Blocks (preview), yield in switch |
| [Java 14](java-14.md) | Mar 2020 | Feature | Switch final, Records (preview), helpful NPEs |
| [Java 15](java-15.md) | Sep 2020 | Feature | Text Blocks final, Sealed Classes (preview), ZGC production |
| [Java 16](java-16.md) | Mar 2021 | Feature | Records final, Pattern instanceof final, Stream.toList() |
| [Java 17](java-17.md) | Sep 2021 | LTS | Sealed Classes final, RandomGenerator, strong encapsulation |
| [Java 18](java-18.md) | Mar 2022 | Feature | UTF-8 default, Simple Web Server, finalization deprecated |
| [Java 19](java-19.md) | Sep 2022 | Feature | Virtual Threads (preview), Structured Concurrency (incubator) |
| [Java 20](java-20.md) | Mar 2023 | Feature | Virtual Threads (preview 2), Scoped Values (incubator) |
| [Java 21](java-21.md) | Sep 2023 | LTS | Virtual Threads final, Sequenced Collections, Pattern switch final |
| [Java 22](java-22.md) | Mar 2024 | Feature | Unnamed variables final, FFM API final, Stream Gatherers (preview) |
| [Java 23](java-23.md) | Sep 2024 | Feature | Generational ZGC default, Markdown Javadoc, Primitive patterns (preview) |
| [Java 24](java-24.md) | Mar 2025 | Feature | Stream Gatherers final, Scoped Values final, Virtual thread pinning fix |
| [Java 25](java-25.md) | Sep 2025 | LTS | Upcoming LTS — features in progress |

---

## Navigation

- [feature-index.md](feature-index.md) — Complete feature checklist organized by version
- [java-version-comparison.md](java-version-comparison.md) — Side-by-side comparison of major version differences

---

## How to Use

- **Quick revision**: Go directly to the version file you need.
- **Interview prep**: Read `feature-index.md` for a complete checklist, then drill into specific version files.
- **Feature lookup**: Use `feature-index.md` to find which version introduced a specific feature.
- **Migration planning**: Use `java-version-comparison.md` for upgrade decisions.

---

## Legend

| Label | Meaning |
|-------|---------|
| **Final** | Stable, production-ready |
| **Preview** | Requires `--enable-preview`; may change in next version |
| **Incubator** | Requires `--add-modules`; API may change significantly |
| **Experimental** | JVM-level; enabled via JVM flags |
| **Deprecated** | Marked for future removal |
| **Removed** | No longer part of the JDK |
