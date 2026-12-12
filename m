From: Ramon Nogueira <ramon@echophase.com>
Subject: [PATCH v3 0/2] fs/dax: fix PMD downgrade on PTE CoW and shared
 read fault replacement
Date: Sat, 12 Dec 2026 11:57:47 -0500
Message-Id: <20261212-dax-shared-read-v2-v3-0-16e3fcd7d492@echophase.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32OXWvCMBSG/4rkepElUWd31SoqONp9CHNuiByTY
 xNR65KsVqX/3bbeDw4HHnjP854rcWgNOvLcuhKLuXEmO1QgHlpEajikSI2qmPBH3mOcMaqgoE6
 DRUUtgqI5p9BX0BVPgQgUkurwaHFjikb6s7yz+1tvUfraVCe0cT6z56Y1Z3WODKM4DnpTHoNIZ
 6fvyI/5jH8l8+Ktcxr4pPtZLD4Wq5f3V7H5TSYXb0dRuAeza6fNltme1F05b2z/vVsNo33sMLk
 GplBBiFJnRw0O75qyLG/KQ6QIGAEAAA==
X-Change-ID: 20261211-dax-shared-read-v2-a8da537939de
To: Dan Williams <djbw@kernel.org>, Matthew Wilcox <willy@infradead.org>, 
 Jan Kara <jack@suse.cz>, Alexander Viro <viro@zeniv.linux.org.uk>, 
 Christian Brauner <brauner@kernel.org>, 
 Alistair Popple <apopple@nvidia.com>, 
 Ritesh Harjani <riteshh@linux.ibm.com>, 
 Goldwyn Rodrigues <rgoldwyn@suse.com>, 
 Andrew Morton <akpm@linux-foundation.org>
Cc: Alison Schofield <alison.schofield@intel.com>, 
 Shiyang Ruan <ruansy.fnst@fujitsu.com>, 
 "Darrick J. Wong" <djwong@kernel.org>, linux-fsdevel@vger.kernel.org, 
 nvdimm@lists.linux.dev, linux-xfs@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Ramon Nogueira <ramon@echophase.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797094668; l=3606;
 i=ramon@echophase.com; s=20261211; h=from:subject:message-id;
 bh=9j5C43dKDLaes5gn2mtfc3+erBHSr6berNRSLmBBw9M=;
 b=uHoybEWVdiLZ4T8bTnoGCdXZgFM2lSflv755Hj6UbZXPwiJ3CDSpG90LP57zPO0uDr7KWA+rx
 0YEa0TRsQhYDY0EpdmYWKBfBxRvKu0eweb+ADQb5xqG8+51tYtr5Av+
X-Developer-Key: i=ramon@echophase.com; a=ed25519;
 pk=tmzoYO1G402Qps9rZlcG4vaSDp0y0tqBrj+iSsGq93s=
X-Endpoint-Received: by B4 Relay for ramon@echophase.com/20261211 with auth_id=1837
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This two-patch series fixes a pre-existing PMD-to-PTE CoW XArray bug
exposed by testing v2, followed by the original fix to stop replacing
existing shared DAX entries on read faults.

1. Patch 1 ("fs/dax: downgrade PMD entry on PTE CoW write fault") fixes
   a pre-existing bug introduced by commit e5d6df73302c ("fsdax: replace
   mmap entry in case of CoW") and exposed by Alison Schofield's v2
   testing. When a 4K PTE CoW write fault hits an existing real PMD
   entry, dax_insert_entry() overwrote the canonical slot of the
   multi-index PMD entry with an order-0 CoW entry without first
   clearing its sibling slots or updating mapping->nrpages. Subsequent
   reads of other pages in that PMD range then loaded the stale CoW
   entry (hitting WARN_ON_ONCE in dax_folio_put() before Patch 2, or
   VM_FAULT_SIGBUS with Patch 2), and eviction triggered
   BUG_ON(inode->i_data.nrpages) in clear_inode(). Fix this by ending
   the CoW iomap iteration under the still-locked PMD entry, downgrading
   the PMD entry to an order-0 entry in dax_downgrade_pmd_entry(), and
   restarting the fault iteration.

2. Patch 2 ("fs/dax: do not replace existing shared DAX entry on read
   faults") is the original v2 fix: restore cow = write && shared in
   dax_insert_entry() so shared read faults do not zap other VMAs or
   overwrite existing entries, with a minor comment wording fix noted by
   Sashiko.

Testing:
Tested on x86_64 (QEMU/KVM with 1 GiB E820 pmem via memmap=1G!4G) and
arm64 (QEMU/HVF with 1 GiB nvdimm) on XFS (mkfs.xfs -d su=2m,sw=1 -m
reflink=1 -b size=4096, mounted -o dax=always, CONFIG_FS_DAX_PMD=y).
Verified 4K CoW writes at the start, middle, and end of a 2 MiB
PMD-mapped reflinked file followed by reading all 512 pages and twin
verification, multiple sequential 4K CoW writes, 4 concurrent reader
threads racing with PMD downgrades, 2 concurrent 4K CoW writers racing
on the same page under CONFIG_FAILSLAB=y injecting GFP_NOWAIT -ENOMEM
into radix_tree_node (27 injections on x86_64, 24 on arm64), shared
read-fault PMD preservation with zero ping-pong faults, and non-CoW PTE
writes into PMDs. All cases pass with zero SIGBUS, zero kernel
warnings/BUGs, and clean unmount. Also verified CONFIG_FS_DAX_PMD=n
builds cleanly on x86_64.

Signed-off-by: Ramon Nogueira <ramon@echophase.com>
---
Changes in v3:
- Add Patch 1 to downgrade existing PMD entries on PTE CoW write faults,
  fixing the SIGBUS reported by Alison Schofield (and the accompanying
  mapping->nrpages leak).
- In Patch 2, update the dax_insert_entry() comment from "on a read
  fault" to "on a non-CoW fault" (per Sashiko review) and note the
  stable backport dependency on Patch 1.
- Link to v2: https://patch.msgid.link/20261211-dax-shared-read-v2-v2-1-8e41cba1deda@echophase.com

Changes in v2:
- No code changes; resend uncorrupted via b4 (v1 was line-wrapped by Gmail's REST API).
- Pick up Reviewed-by from Jan Kara.
- Add Alistair Popple and Alison Schofield to recipients.
- Link to v1: https://patch.msgid.link/CAMM96J2Ma3gSwZAtF2S2XNWxP4wBtN5VxYRY_KQO3fqNGztrEA@mail.gmail.com

---
Ramon Nogueira (2):
      fs/dax: downgrade PMD entry on PTE CoW write fault
      fs/dax: do not replace existing shared DAX entry on read faults

 fs/dax.c | 148 ++++++++++++++++++++++++++++++++++++++++++++++++++-------------
 1 file changed, 117 insertions(+), 31 deletions(-)
---
base-commit: 9437ee8b6cf607e883b36e44bd755968daaebd48
change-id: 20261211-dax-shared-read-v2-a8da537939de

Best regards,
--  
Ramon Nogueira <ramon@echophase.com>

