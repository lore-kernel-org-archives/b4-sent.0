From: Dickson Wu <dickson.wu@certik.com>
Subject: [PATCH 6.1.y 0/3] zram: wait for backing reads before partial I/O
 uses the page
Date: Sun, 29 Nov 2026 17:58:39 +0000
Message-Id: <20261129-zram-sync-61c-v1-0-01e080d45ad1@certik.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAM9nDGsC/1WNSw7CMAxEr1J5jUsdqkhwFcQiH5cGQYLigihV7
 04CK5bzNPNmAeEcWODQLJD5GSSkWAJtGnCjiWfG4EsG1SlNpPb4zuaGMkeHmhyqbmBvup7croe
 yuWcewuvrO4JuqZ3h9MPysBd2U3XVojXCaLOJbqxIOPoppStWvv37gHX9ALh4QyOmAAAA
X-Change-ID: 20261129-zram-sync-61c-20feda041c34
To: stable@vger.kernel.org
Cc: hch@lst.de, akpm@linux-foundation.org, senozhatsky@chromium.org, 
 minchan@kernel.org, ngupta@vflare.org, linux-block@vger.kernel.org, 
 axboe@kernel.dk, shenxiaogll@gmail.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795975119; l=2081;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=A+9i1hX0s9Fs7qaRsUF0gZiZ5S6b2s8PRPHRPjuAkFo=;
 b=hnIxPFG6NJguvTF7tfRCYgZAVmcYRIiCM2inp4MFr1MuH/TaVZNb4ERHxzWImFtI9B9ltHyIe
 BppRUN8QtC9AVElp7hI9sDLMcgBDflwvZdExMFUwSxft9wzDqtVeGYX
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This replaces a 6.1 backport of commit 732fd9f0b9c1 ("zram: fix
use-after-free in zram_bvec_write_partial()"), which failed to apply
in <2026061535-fraying-pronto-cba0@gregkh>.

On 6.1 a partial read or write of a written-back slot goes through
read_from_bdev_sync(), but its worker only submits the read and
returns. The caller then copies from or frees the temporary page while
the read is still in flight. Upstream fixed that worker in commit
4e3c87b9421d ("zram: fix synchronous reads") and commit 1e9460d132cc
("zram: return errors from read_from_bdev_sync"), which never came to
6.1. This series backports those two plus commit 1b1a4e4d6797 ("zram:
read slot block idx under slot lock").

The one-line upstream fix itself isn't included. It passes a NULL
parent to pick the sync path, but 6.1 picks it by partial_io, and a NULL
parent on a written-back slot returns -EOPNOTSUPP there. After patches
1 and 2 the partial path already waits and returns the read status.

Tested on v6.1.193:
- arm64 with 64K pages (the only config that uses the sync worker),
  W=1 build of drivers/block/zram/zram_drv.o, base vs patched with the
  same config, no new warnings.
- In a QEMU guest, a slot was written back to a backing device, then
  read and written with partial I/O. Both data checks failed on the
  base kernel and passed with the series.
- A full-page writeback smoke boot passed on both kernels.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.

---
Christoph Hellwig (2):
      zram: fix synchronous reads
      zram: return errors from read_from_bdev_sync

Sergey Senozhatsky (1):
      zram: read slot block idx under slot lock

 drivers/block/zram/zram_drv.c | 39 ++++++++++++++++++---------------------
 1 file changed, 18 insertions(+), 21 deletions(-)
---
base-commit: 1ca1436ccc68275d0b43b6a730b3940fcc46b7c2
change-id: 20261129-zram-sync-61c-20feda041c34

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

