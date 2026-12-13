From: Ambrose Feinstein <ambrose.feinstein@gmail.com>
Date: Sat, 12 Dec 2026 20:13:55 -0800
Subject: [PATCH] fuse: flush cached times without the caller's credentials
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-fuse-flush-times-nocreds-v1-1-c9f9a6a05efb@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yXMQQ6CQAxA0auQrm1CK4HEqxgXOrRQgoOZMsaEc
 HdGXb7F/xu4JBOHS7VBkre5LbGAThWE8R4HQeuLgWtuiYlRswvqnH3E1Z7iGJeQpHfsqOm01TM
 pE5T8lUTt81tfb397fkwS1u8P9v0Azf4zZHwAAAA=
X-Change-ID: 20261212-fuse-flush-times-nocreds-7147f6f31f21
To: Miklos Szeredi <miklos@szeredi.hu>
Cc: fuse-devel@lists.linux.dev, 
 Ambrose Feinstein <ambrose.feinstein@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797135251; l=2902;
 i=ambrose.feinstein@gmail.com; s=linux; h=from:subject:message-id;
 bh=tK0EtVUY19qNKw0BQnKkrmR6WRaFhvIQIoLB+qR28Ts=;
 b=K9A/RcgBQcAXYmzCPn+Z4pR+JeEWH975ygiOT/hFdKF8xtGmWBcWkDzW/Rjq/skSGw4bbkh71
 UWzsAyno3T4DrAwl/OlCETCV0U8VIVb9X4vZrnpqNov7OSjDkK4BBv0
X-Developer-Key: i=ambrose.feinstein@gmail.com; a=ed25519;
 pk=cGW5iyUo80W7KwA4nTE6cdQVUh8Kyevyix21D+Puk8o=
X-Endpoint-Received: by B4 Relay for ambrose.feinstein@gmail.com/linux with auth_id=1859
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With the writeback cache, fuse_flush_times() sends the kernel's cached
times with the credentials of whichever task writes the inode back,
often a kworker: the flusher, or fuse_vma_close() after mmput_async().
For a server outside the initial user namespace, the kworker's
credentials don't map, so since commit c9582eb0ff7d ("fuse: Fail all
requests with invalid uids or gids") the request fails with -EOVERFLOW.
The inode is clean by then, so the times are never sent, and once the
inode is evicted the file's mtime becomes that of the last WRITE.

From fuse_vma_close() the failure is also recorded with
mapping_set_error(), even though no data was lost, so the next syncfs(),
fsync() or close() of the file fails.  This is how the issue was
discovered: a build tool writing outputs via mmap() failed intermittently
within a fuse sandbox.

Send the times with nocreds, as writeback already sends WRITEs.

Fixes: c9582eb0ff7d ("fuse: Fail all requests with invalid uids or gids")
Signed-off-by: Ambrose Feinstein <ambrose.feinstein@gmail.com>
---
The script below demonstrates a lost mtime update, using libfuse's
example/passthrough_ll as the server.  It creates a file, waits
briefly, writes, sleeps again, and calls sync(), which will flush
the inode from a kworker.  It prints the file's mtime as seen through
the fuse mount, then the backing file's mtime, and the requests the
server received.

Without the fix, there is no SETATTR, and the backing file's mtime
is about two seconds later.  With it, a SETATTR follows the WRITE,
and the mtimes match.

    #!/bin/sh
    # Usage: repro.sh PASSTHROUGH_LL
    # PASSTHROUGH_LL should be a build of libfuse's example/passthrough_ll.
    d=$(mktemp -d)
    mkdir "$d/src" "$d/mnt"
    unshare -Urm sh -c '
    "$1" -d -s -o source="$2/src",writeback "$2/mnt" 2>&1 | grep -o "opcode: [A-Z]*" &
    until mountpoint -q "$2/mnt"; do sleep 0.1; done
    # One process, so that no close flushes the times before sync() does.
    python3 -c "import os, sys, time; fd = os.open(sys.argv[1], os.O_WRONLY|os.O_CREAT); time.sleep(0.1); os.write(fd, bytes(1)); time.sleep(2); os.sync()" "$2/mnt/f"
    stat -c "%y %n" "$2/mnt/f" "$2/src/f"
    umount "$2/mnt"
    wait
    ' sh "$1" "$d"

Tested on fuse/for-next in an arm64 VM, with and without the fix.
---
 fs/fuse/dir.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/fs/fuse/dir.c b/fs/fuse/dir.c
index 1caf4e6b2f8e..fe73af10c697 100644
--- a/fs/fuse/dir.c
+++ b/fs/fuse/dir.c
@@ -2148,6 +2148,7 @@ int fuse_flush_times(struct inode *inode, struct fuse_file *ff)
 		inarg.fh = ff->fh;
 	}
 	fuse_setattr_fill(fm->fc, &args, inode, &inarg, &outarg);
+	args.nocreds = true;
 
 	return fuse_simple_request(fm, &args);
 }

---
base-commit: a316cba8eb36442d3a7a9d077cae2ff0d23d5942
change-id: 20261212-fuse-flush-times-nocreds-7147f6f31f21

