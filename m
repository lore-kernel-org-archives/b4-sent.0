From: Han Gao <gaohan@iscas.ac.cn>
Subject: [PATCH v2 0/2] riscv: kexec: fix kexec_file with CMA-backed
 segments
Date: Fri, 11 Dec 2026 14:17:04 +0800
Message-Id: <20261211-riscv-kexec-cma-fixes-v2-0-839d5393018f@iscas.ac.cn>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAGCVG2sC/yXM0QqCQBCF4VeRuW5ANzLXVwkv1umYk2ixoyKI7
 95Wlx+H/+xkiAqjOtspYlXT15TgThlJH6YHWO/J5HJXFrk7c1STlQdsEJYxcKcbjH0rpb/6Kly
 ko9S+I35DSm/N37a0T8j8PaPj+AC0/2OweQAAAA==
X-Change-ID: 20261023-riscv-kexec-cma-fixes-9bc69798a5cf
To: Paul Walmsley <pjw@kernel.org>, Palmer Dabbelt <palmer@dabbelt.com>, 
 Albert Ou <aou@eecs.berkeley.edu>, Alexandre Ghiti <alex@ghiti.fr>, 
 Andrew Morton <akpm@linux-foundation.org>, Alexander Graf <graf@amazon.com>, 
 Pasha Tatashin <pasha.tatashin@soleen.com>, 
 Baoquan He <baoquan.he@linux.dev>, Nathan Chancellor <nathan@kernel.org>, 
 Nick Desaulniers <ndesaulniers@google.com>, 
 Bill Wendling <morbo@google.com>, Justin Stitt <justinstitt@google.com>, 
 Li Zhengyu <lizhengyu3@huawei.com>, Mike Rapoport <rppt@kernel.org>, 
 Pratyush Yadav <pratyush@kernel.org>, Yao Zi <me@ziyao.cc>
Cc: linux-riscv@lists.infradead.org, llvm@lists.linux.dev, 
 kexec@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Han Gao <rabenda.cn@gmail.com>, stable@vger.kernel.org, 
 Kevin Hilman <khilman@baylibre.com>, Han Gao <gaohan@iscas.ac.cn>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796969833; l=1827;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=JavIJcK1fT1SpZ/bvr1Tl5ooUHXh5PPsLpDMWhllF1Q=;
 b=K+ILK+ZhcUbApJo8PVGNFNe1oF0Ox8w3FWzr9PZbmXeeDafFrf8Bo6VdvNt8+w9I8sbmsP2Ln
 9hxBtrRUp8AA/pzfqpYzHPqLT/P70Ek1OEmv2KxYkeBFXP/Lgs56zEr
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

I ran into these while doing kexec_file reboots in a loop on a Zhihe
A210 board. Things mostly worked, but every few rounds the next kernel
would hang or purgatory would spin, depending on where the segments and
the DTB happened to land.

Patch 1 lets the RISC-V relocation code turn the MMU off even when the
entry list has no indirection page, which is the normal case now that
segments can be allocated from CMA. Patch 2 fixes the purgatory
relocations, which assumed a PC-relative low part always sits right
after its high part. Without patch 2, kexec_file is broken on every
reboot with a clang-built kernel.

The generic kexec patches from v1 have been applied to the kexec tree,
and the DTB reservation patch is in mainline, so v2 only carries the
two RISC-V patches.

---
Changes in v2:
- Drop "kexec_file: Honor the segment alignment for CMA allocations" and
  "kexec_core: Clear the unused part of CMA segments", applied to the
  kexec-7.5 branch of liveupdate/linux.git.
- Drop "riscv: mm: Reserve the DTB before scanning reserved memory",
  merged as fc91dacd0c2b.
- Add Cc: stable to both patches.
- Collect Tested-by from Kevin.
- Rebase onto riscv for-next.
- Link to v1: https://lore.kernel.org/r/20261023-riscv-kexec-cma-fixes-v1-0-825b90ea23c4@iscas.ac.cn

---
Han Gao (2):
      riscv: kexec: Disable the MMU before walking the entry list
      riscv: kexec_file: Pair PC-relative low parts with their high parts

 arch/riscv/kernel/kexec_relocate.S     | 29 ++++++------
 arch/riscv/kernel/machine_kexec_file.c | 84 ++++++++++++++++++++++++++--------
 2 files changed, 79 insertions(+), 34 deletions(-)
---
base-commit: cdd490c34b760202b36e0d855a5aaa847a036431
change-id: 20261023-riscv-kexec-cma-fixes-9bc69798a5cf

Best regards,
-- 
Han Gao <gaohan@iscas.ac.cn>

