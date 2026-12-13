From: Colton Pawielski <colton.pawielski@gmail.com>
Date: Sun, 13 Dec 2026 23:25:05 +0000
Subject: [PATCH] io_uring/memmap: give ring mappings the kernel's cache
 colour
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-upstream-io_uring-mmap-colour-v1-1-6411733081b5@gmail.com>
X-B4-Tracking: v=1; b=H4sIAFApH2sC/x3MSwqEMAwA0KtI1gbaCg7MVUSk1ugE7IfUiiDe3
 TLLt3k3ZBKmDN/mBqGTM8dQodsG3M+GjZCXajDK9NroDkvKh5D1yHEqwmFD721CF/dYBJe10/O
 HVD8rB/VIQitf/38Yn+cFmXeBzG8AAAA=
X-Change-ID: 20261213-upstream-io_uring-mmap-colour-df31b7e06b0c
To: Jens Axboe <axboe@kernel.dk>
Cc: io-uring@vger.kernel.org, Helge Deller <deller@gmx.de>, 
 linux-sh@vger.kernel.org, stable@vger.kernel.org, 
 Colton Pawielski <colton.pawielski@gmail.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797204304; l=5069;
 i=colton.pawielski@gmail.com; s=20261021; h=from:subject:message-id;
 bh=IHv5PqAAczHtDz4wUhd0w3jwjWbhspuPRvoFz/mqaBg=;
 b=i/sn30igqzkO1PI03Plr5iJOIHT1y5DvKGkwLhkQ+VC8JuKJsf2lygssigVePaKIrT4v6kCzE
 uoTscZO3fOHBhnw2Y50cqfPtkBJvk/YSSzlMffV3jFlizGDMcsq4Irl
X-Developer-Key: i=colton.pawielski@gmail.com; a=ed25519;
 pk=QFoKkkRiV70QY509+evUr/DtmgPqjU3fLV0TaScMuE4=
X-Endpoint-Received: by B4 Relay for colton.pawielski@gmail.com/20261021 with auth_id=1266
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

io_uring_get_unmapped_area() gives the architecture a NULL file and
MAP_SHARED so that, on CPUs with aliasing data caches, the user
mapping of the rings gets the same cache colour as the kernel's
mapping of the same pages. The colour comes from pgoff, but pgoff is
only set to the kernel address on parisc (SHM_COLOUR). Everywhere else
it is 0, so architectures that colour shared mappings by pgoff (sh,
mips, sparc64, arm with a VIPT aliasing cache, ...) always place the
mapping at colour 0, whatever the colour of the kernel address. This
affects every region mapped through this path: the SQ/CQ rings, the
SQ entries, provided buffer rings and zcrx regions.

On an SH7751R (32 KiB 2-way D-cache, 16 KiB per way, 4 KiB pages),
whenever the colours differ, the kernel and the application use
different cache lines for the same memory: io_uring_enter() does not
see the SQ tail the application wrote and submits nothing, and the
application does not see the CQEs.

Pass the kernel address as pgoff on every architecture, as the comment
above it already describes. Nothing changes on parisc, which already
got this pgoff. Architectures that do not colour shared anonymous
mappings ignore pgoff when there is no file.

Tested on an SH7751R (I-O DATA LANDISK). Before, NOPs on rings of 4
and 64 entries did not complete in most runs, while rings of 256
entries and more happened to work, presumably because their memory
comes from higher-order allocations, which are 16 KiB aligned and so
have colour 0. With this patch, rings of 4 to 4096 entries complete
batches of NOPs and an IORING_OP_READ with the expected user_data and
results.

Fixes: 32832a407a71 ("io_uring: Fix io_uring mmap() by using architecture-provided get_unmapped_area()")
Cc: stable@vger.kernel.org
Signed-off-by: Colton Pawielski <colton.pawielski@gmail.com>
---
Reproducer: before this patch it failed in 3 of 5 runs on the SH7751R
(it passes when the kernel's ring page happens to have colour 0);
after it, every run gives "io_uring_enter() = 1, CQ tail 1, user_data 42".

  /* Submit one IORING_OP_NOP and check that it completes. */
  #include <linux/io_uring.h>
  #include <stdio.h>
  #include <string.h>
  #include <sys/mman.h>
  #include <sys/syscall.h>
  #include <unistd.h>

  int main(void)
  {
  	struct io_uring_params p;
  	struct io_uring_sqe *sqe;
  	struct io_uring_cqe *cqe;
  	char *sq, *cq;
  	int fd, ret;

  	memset(&p, 0, sizeof(p));
  	fd = syscall(__NR_io_uring_setup, 4, &p);
  	if (fd < 0)
  		return perror("io_uring_setup"), 1;
  	sq = mmap(NULL, p.sq_off.array + p.sq_entries * 4, PROT_READ | PROT_WRITE,
  		  MAP_SHARED, fd, IORING_OFF_SQ_RING);
  	cq = mmap(NULL, p.cq_off.cqes + p.cq_entries * sizeof(*cqe),
  		  PROT_READ | PROT_WRITE, MAP_SHARED, fd, IORING_OFF_CQ_RING);
  	sqe = mmap(NULL, p.sq_entries * sizeof(*sqe), PROT_READ | PROT_WRITE,
  		   MAP_SHARED, fd, IORING_OFF_SQES);
  	if (sq == MAP_FAILED || cq == MAP_FAILED || sqe == MAP_FAILED)
  		return perror("mmap"), 1;

  	memset(sqe, 0, sizeof(*sqe));
  	sqe->opcode = IORING_OP_NOP;
  	sqe->user_data = 42;
  	((unsigned int *)(sq + p.sq_off.array))[0] = 0;
  	__atomic_store_n((unsigned int *)(sq + p.sq_off.tail), 1, __ATOMIC_RELEASE);

  	ret = syscall(__NR_io_uring_enter, fd, 1, 1, IORING_ENTER_GETEVENTS, NULL, 0);
  	cqe = (struct io_uring_cqe *)(cq + p.cq_off.cqes);
  	printf("io_uring_enter() = %d, CQ tail %u, user_data %llu\n", ret,
  	       __atomic_load_n((unsigned int *)(cq + p.cq_off.tail), __ATOMIC_ACQUIRE),
  	       (unsigned long long)cqe->user_data);
  	return ret != 1 || cqe->user_data != 42;
  }

IORING_SETUP_NO_MMAP rings are still incoherent on aliasing caches:
the kernel vmap()s the user pages at an unrelated colour, and on the
SH7751R the rings only work when the user memory starts at a 16 KiB
boundary. This patch does not change that; one option would be to
refuse NO_MMAP (and user-provided buffer rings) when
cpu_dcache_is_aliasing() is true. I can send that if it is wanted.

The bug was reproduced and the fix written with the help of an AI
coding assistant (Claude). I have reviewed the change and run the
tests above on the hardware.
---
 io_uring/memmap.c | 3 +--
 1 file changed, 1 insertion(+), 2 deletions(-)

diff --git a/io_uring/memmap.c b/io_uring/memmap.c
index 8d88fc7221afa98af4379240b637ed16719ba660..630eb60acf1fff6783f000b403c90d702ce4d598 100644
--- a/io_uring/memmap.c
+++ b/io_uring/memmap.c
@@ -385,10 +385,9 @@ unsigned long io_uring_get_unmapped_area(struct file *filp, unsigned long addr,
 	 */
 	filp = NULL;
 	flags |= MAP_SHARED;
-	pgoff = 0;	/* has been translated to ptr above */
+	pgoff = (uintptr_t)ptr >> PAGE_SHIFT;
 #ifdef SHM_COLOUR
 	addr = (uintptr_t) ptr;
-	pgoff = addr >> PAGE_SHIFT;
 #else
 	addr = 0UL;
 #endif

---
base-commit: e1a93c1918306748a44cba93fdb3acc0cbfc2c68
change-id: 20261213-upstream-io_uring-mmap-colour-df31b7e06b0c

Best regards,
-- 
Colton Pawielski <colton.pawielski@gmail.com>

