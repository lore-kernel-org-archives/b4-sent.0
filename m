From: Weidong Wang <weidongw@illinois.edu>
Date: Thu, 03 Dec 2026 18:59:09 -0600
Subject: [PATCH] btrfs: send: only skip the exact security.capability xattr
 name
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-kbug-l1999-v1-1-d786c2c1a2a3@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAFwQEmsC/yXMQQ5AMBBA0avIrDVpR5C6ilhUDQZBWkQi7q5Yv
 sX/F3hyTB6K6AJHB3te5gAVR2B7M3ckuAkGlJgplIkY670Tk9JaC5unqsEc0UgLIVgdtXx+s7L
 67fd6ILu9B7jvB+X+7dZuAAAA
X-Change-ID: 20261203-kbug-l1999-c751d2722a0c
To: David Sterba <dsterba@suse.com>
Cc: Chris Mason <mason@kernel.org>, Filipe Manana <fdmanana@suse.com>, 
 Marcos Paulo de Souza <mpdesouza@suse.com>, linux-btrfs@vger.kernel.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796345948; l=1739;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=nFQ0P4wDhDw/jggfzpEm+4a/+0D8ezsUhkOJPjBdIJI=;
 b=5dz9luQXge0VA0LYcm6XrYiXKTlA/gqwfeQs9RyjNmK+CEWx3avTO2ReBJwnzy0hr+bkKrK8x
 JpmKN+FXu0dDAfXA4pSBWYnP7n7ol3FHX4squJkxuzg62L/5b+BN28g
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

__process_new_xattr() skips xattrs for which strncmp(name,
XATTR_NAME_CAPS, name_len) is zero, because file capabilities are sent
later by finish_inode_if_needed(). The comparison is bounded by the
length of the stored name, so any name that is a prefix of
security.capability, such as security.cap, also matches. That xattr is
never sent, since finish_inode_if_needed() only emits the exact name,
and it is missing on the receiving side.

Compare the length and the bytes so that only security.capability is
skipped.

Found by a static analysis tool.

Fixes: 89efda52e6b6 ("btrfs: send: emit file capabilities after chown")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1): fs/btrfs/send.o; no new
  warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 fs/btrfs/send.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/fs/btrfs/send.c b/fs/btrfs/send.c
index 3cc7749f0452..611baab803d3 100644
--- a/fs/btrfs/send.c
+++ b/fs/btrfs/send.c
@@ -4862,7 +4862,8 @@ static int __process_new_xattr(int num, struct btrfs_key *di_key,
 	struct posix_acl_xattr_header dummy_acl;
 
 	/* Capabilities are emitted by finish_inode_if_needed */
-	if (!strncmp(name, XATTR_NAME_CAPS, name_len))
+	if (name_len == strlen(XATTR_NAME_CAPS) &&
+	    !memcmp(name, XATTR_NAME_CAPS, name_len))
 		return 0;
 
 	/*

---
base-commit: b693d14c8bd748cc06c23375c146bc1a3c0cc22f
change-id: 20261203-kbug-l1999-c751d2722a0c

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

