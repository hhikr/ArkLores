# 书签重构实施计划

目标是让玩家从不同资料摘录完整原文、组织主题并返回来源。Flutter、Riverpod 和 SQLite 沿用现有结构。设计见 docs/superpowers/specs/2026-12-23-bookmark-evidence-design.md。各模块按接口独立开发，在现有分支集成，保留工作区已有改动。

- [ ] 存储。在 test/core/userdata 中先测旧表迁移和重叠，更新 user_data_store.dart 的事务迁移、分页、快照、收藏夹关系和撤销。按 created_at 排序。验证同起点不同终点、重命名与删夹保留条目。
- [ ] 选区。在 test/features 下测单击、长按、跨行和手柄，新增共享选区组件，接入 story_reader_page.dart 和 story_bookmarks_sheet.dart。测试嵌套书签和返回原文。
- [ ] 浏览。在 bookmarks_page.dart 和 materials_page.dart 接入分页、收藏夹及来源分组，story_art_gallery_page.dart 共用封面卡片。验证搜索、分页和无封面。
- [ ] 摘录编辑。在 bookmark_editor.dart 实现多选收藏夹与批注，新增语义来源适配和跳转。逐项验证年表、档案、语音、图鉴、补充资料及两款游戏。
- [ ] 合并核验。运行 flutter --no-version-check analyze --no-pub 和 flutter --no-version-check test --no-pub，检查迁移及界面回归。只改动与功能有关的文件。
