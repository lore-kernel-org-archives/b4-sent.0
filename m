From: Gleb Pesin <dormancygrace@gmail.com>
Subject: [PATCH v2 0/2] riscv: Fix xtheadvector status handling on trap
 entry
Date: Mon, 14 Dec 2026 20:22:21 +0200
Message-Id: <20261214-riscv-xtheadvector-vs-v2-0-c40e59b94766@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WOQQ6CMBBFr2K6ttpWAXHlPQyLaRnoGKGmxQZDu
 LstHsDl+/Pn5S8soCcM7LpbmMdIgdyYQO13zFgYe+TUJmZKqFIKUXJPwUQ+TxahjWgm53kM/AI
 nqeQZqgJrln5fHjuaN++9+XF460fqZ1luaAjItYfR2BwZ1+J8zGE+WgpJ/NlWRZkl/wZEyQXXQ
 mAB2tRdBbd+AHoejBtYs67rF3I+rUzpAAAA
X-Change-ID: 20261006-riscv-xtheadvector-vs-8a31214a75e9
In-Reply-To: <20261006-riscv-xtheadvector-vs-v1-0-b00e5abc9f7a@gmail.com>
References: <20261006-riscv-xtheadvector-vs-v1-0-b00e5abc9f7a@gmail.com>
To: Paul Walmsley <pjw@kernel.org>, Palmer Dabbelt <palmer@dabbelt.com>, 
 Albert Ou <aou@eecs.berkeley.edu>, Alexandre Ghiti <alex@ghiti.fr>
Cc: linux-riscv@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Andy Chiu <tchiu@tenstorrent.com>, 
 Charlie Jenkins <thecharlesjenkins@gmail.com>, stable@vger.kernel.org, 
 Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797272542; l=1898;
 i=dormancygrace@gmail.com; s=20261006; h=from:subject:message-id;
 bh=tBY7eKsuaNnQJ/rc331hkniI4T0IJ5ZKPtjdbaNJ2hU=;
 b=D2bQY0GS6w16lbZQIISmrLYmXOQ1SF0M9nddxfFwmRgZKnBE42zbPtoh+DVlhrJ75x+Md0A9r
 4LjnTB76SiNDiumn+RVRKZaWFZkNSPkBnSOAtXQPlyM44+ONA9PAbXW
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=Ha8pk6XE0bhPh/mNtu1MKWgYqiX+CxZdhLyDR1rgD/M=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/20261006 with auth_id=1121
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On T-Head C906, a trap from userspace can leave the vector unit
enabled in the kernel. The entry code clears the standard VS field,
but xtheadvector uses sstatus bits 24:23. On RV64 the entry mask
clears bit 23 through SR_SPELP, leaving bit 24 set for both Clean
and Dirty contexts.

Expose the vendor extension constants to assembly and use an
alternative in handle_exception to clear both bits on xtheadvector
systems. The interrupted status saved in pt_regs is unchanged.

The v1 measurements used a Sipeed NanoKVM (SG2002, C906, VLEN 128)
running downstream Linux 7.2.9. With a userspace vector workload,
the vector unit was still enabled in 12,420 of 12,433 timer
interrupts before the series and in 0 of 12,370 afterwards. These
are the original measurements. For v2, I checked that entry.S
assembles on v7.4-rc7 with and without CONFIG_RISCV_ISA_XTHEADVECTOR.

Changes in v2:
- Drop the riscv_v_is_on() fix. Commit abf33d62127f ("riscv: do not
  read csr in vector context switch") removed its only caller.
- Rebase the two remaining patches on v7.4-rc7. Their diffs are
  unchanged apart from context.
- Link to v1: https://lore.kernel.org/r/20261006-riscv-xtheadvector-vs-v1-0-b00e5abc9f7a@gmail.com

OpenAI Codex helped prepare this revision and check the assembly.

---
Gleb Pesin (2):
      riscv: Make the vendor extension headers usable from assembly
      riscv: Disable the xtheadvector unit on kernel entry

 arch/riscv/include/asm/vendor_extensions.h       | 28 ++++++++++++++----------
 arch/riscv/include/asm/vendor_extensions/thead.h |  8 +++++--
 arch/riscv/kernel/entry.S                        | 11 ++++++++--
 3 files changed, 31 insertions(+), 16 deletions(-)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261006-riscv-xtheadvector-vs-8a31214a75e9

Best regards,
--  
Gleb Pesin <dormancygrace@gmail.com>

