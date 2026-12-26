From: Jim Cromie <jim.cromie@gmail.com>
Subject: [PATCH v3 0/6] dyndbg,vmlinux.lds.h: enforce i386 section
 alignment in BOUNDED_SECTION macros
Date: Sat, 26 Dec 2026 11:35:14 -0700
Message-Id: <20261226-vmlinux-lds-v3-0-245fba1c80de@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/23MTQqDMBBA4auEWTsliTGkrnqP0kWMiQ74U5I2W
 MS7F11Z6PbB+1ZIPpJPULMVos+UaJ6gZmXBwPV26jxSCzUDyaUWQgrM40DTe8GhTdhUVyW4UNq
 YCgoGz+gDLYd2fxQMekqvOX4OPIu9/neyQI7qaoQJZaic47dutDRc3DzC7mR5fsvfVyJHHTQ3t
 gmWK3l+t237AlbplNXiAAAA
X-Change-ID: 20261121-vmlinux-lds-b59410146885
To: Arnd Bergmann <arnd@arndb.de>, Jason Baron <jbaron@akamai.com>, 
 Luis Chamberlain <mcgrof@kernel.org>, Petr Pavlu <petr.pavlu@suse.com>, 
 Daniel Gomez <da.gomez@kernel.org>, Sami Tolvanen <samitolvanen@google.com>, 
 Aaron Tomlin <atomlin@atomlin.com>, 
 Andrew Morton <akpm@linux-foundation.org>
Cc: linux-kernel@vger.kernel.org, linux-arch@vger.kernel.org, 
 linux-modules@vger.kernel.org, Andy Whitcroft <apw@canonical.com>, 
 Joe Perches <joe@perches.com>, Jim Cromie <jim.cromie@gmail.com>, 
 Louis Chauvet <louis.chauvet@bootlin.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798310136; l=3979;
 i=jim.cromie@gmail.com; s=20260203; h=from:subject:message-id;
 bh=mADY4Y4649EBVwl6zpyKhfec7rkdCPMM4PX0dNSjRsU=;
 b=xvlSTziXhXksS1MCJzzIMstpqMHoOhle95FYnt2HoKw1mcZqjy7k7C5h2d9UG5uvUKvZw5tkb
 XFORmcPK9RzBHNXtvw6WgoTN356slc3JS1L0IPDRQ9M9Ic+kv2aN/aD
X-Developer-Key: i=jim.cromie@gmail.com; a=ed25519;
 pk=C6E5ODlPQo7ZBynATXH9wg7K6HxP0pIXyf4s38Qw0XE=
X-Endpoint-Received: by B4 Relay for jim.cromie@gmail.com/20260203 with auth_id=958
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series hardens the BOUNDED_SECTION_* linker script macros with
explicit alignment directives so sections following an unaligned or
non-8-byte-multiple table cannot inherit a smaller alignment on i386.
On i386, struct ddebug_class_map is 32 bytes today (with __aligned(8)),
so mainline is safe for now; however, follow-up classmap patches shrink
it without __aligned(8), which lets __start___dyndbg inherit the
4-byte-aligned location counter `.` unless BOUNDED_SECTION_* enforces
ALIGN(8) itself.

1. Drop the unused HEADERED_SECTION* macros from vmlinux.lds.h.

2. Move BOUNDED_SECTION_* macros from vmlinux.lds.h into
   include/asm-generic/bounded_sections.lds.h so dyndbg.lds.h can pull
   in BOUNDED_SECTION_BY() without including all of vmlinux.lds.h from
   scripts/module.lds.S.

3. Add explicit ALIGN(8) defaults to BOUNDED_SECTION_* (with _ALIGNED
   variants for non-8-byte tables including EXCEPTION_TABLE, BTF,
   BTF_INLINE, ORC_UNWIND_TABLE, TRACEDATA, INIT_SETUP, and NOTES).

4. Remove now-redundant outer `. = ALIGN(8);` directives preceding
   BOUNDED_SECTION* uses in vmlinux.lds.h (including the one added by
   cb44c7cea16f in FTRACE_EVENTS()).

5. Add include/asm-generic/dyndbg.lds.h with DYNDBG_SECTIONS() for
   vmlinux.lds.h and MOD_DYNDBG_SECTIONS() (`0 : ALIGN(8)` + `KEEP`) for
   scripts/module.lds.S, preserving __dyndbg_classes before __dyndbg.

6. Generalize checkpatch linker script macro exceptions to match any
   *.lds.h via a single `$is_linker_file` regex across all 4 checks.

NB: most of this patchset was split out of a larger series fixing
dyndbg-classmaps.

Signed-off-by: Jim Cromie <jim.cromie@gmail.com>
---
Changes in v3:
- Rebased onto a79543c10b20 (origin/master).
- Patch 2: align SPDX to GPL-2.0-only, rename include guard to
  __ASM_GENERIC_BOUNDED_SECTIONS_LDS_H, and clarify why the header is
  split out.
- Patch 3: correct struct ddebug_class_map (32 bytes on i386; latent
  issue with follow-up classmap patches) and orc_header[] array notes;
  convert BTF_INLINE to _ALIGNED and wrap INIT_SETUP to <=100 cols.
- Patch 4: also drop the `. = ALIGN(8);` added by cb44c7cea16f before
  BOUNDED_SECTION_BY(_ftrace_eval_map, _ftrace_eval_maps).
- Patch 5: preserve __dyndbg_classes before __dyndbg order, add blank
  line after #include, fix v2 description, and drop Reviewed-by: from
  v1 pending re-ack on the rewritten MOD_DYNDBG_SECTIONS().
- Link to v2: https://lore.kernel.org/r/20261123-vmlinux-lds-v2-0-6f608abfa042@gmail.com

Changes in v2:
- Drop unused HEADERED_SECTION* macros from vmlinux.lds.h before
  moving BOUNDED_SECTION_* to bounded_sections.lds.h.
- Fix broken `/\.lds\.h$` regexes in checkpatch.pl (remove leading `/`).
- Introduce single `$is_linker_file = '\.lds\.h$'` in checkpatch.pl
  for all 4 `.lds.h` checks (Joe Perches).
- Link to v1: https://lore.kernel.org/r/20261121-vmlinux-lds-v1-0-49818f3f5cc0@gmail.com

---
Jim Cromie (6):
      vmlinux.lds.h: drop unused HEADERED_SECTION* macros
      vmlinux.lds.h: refactor BOUNDED_SECTION_* macros into bounded_sections.lds.h
      vmlinux.lds.h: enforce ALIGN(8) in BOUNDED_SECTION_* macros
      vmlinux.lds.h: remove redundant ALIGN(8) directives
      dyndbg.lds.h: keep __dyndbg sections explicitly in module linker script
      checkpatch: generalize linker script exceptions to *.lds.h

 MAINTAINERS                                |  1 +
 include/asm-generic/bounded_sections.lds.h | 31 +++++++++++++
 include/asm-generic/dyndbg.lds.h           | 19 ++++++++
 include/asm-generic/vmlinux.lds.h          | 72 +++++++-----------------------
 scripts/checkpatch.pl                      | 11 ++---
 scripts/module.lds.S                       |  2 +
 6 files changed, 74 insertions(+), 62 deletions(-)
---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261121-vmlinux-lds-b59410146885

Best regards,
-- 
Jim Cromie <jim.cromie@gmail.com>

