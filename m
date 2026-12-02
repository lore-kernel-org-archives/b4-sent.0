From: Anh Nguyen Hoang <anhnh.4work@gmail.com>
Date: Wed, 02 Dec 2026 10:01:56 -0600
Subject: [PATCH] smb: client: fix shift of SID authority[0] in
 sid_to_key_str()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261202-kbug-l990-v1-1-0f894e0f1d77@gmail.com>
X-B4-Tracking: v=1; b=H4sIAPNAEGsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIKGbnVSarptjaWmga26cbJBsYmlqmpSapgRUX1CUmpZZATYrOhbCLy5
 NykpNLgEZoFRbCwA0qnfvbQAAAA==
X-Change-ID: 20261202-kbug-l990-73c0c4955bef
To: Paulo Alcantara <pc@manguebit.org>, Namjae Jeon <linkinjeon@kernel.org>
Cc: Ronnie Sahlberg <ronniesahlberg@gmail.com>, 
 Shyam Prasad N <sprasad@microsoft.com>, Tom Talpey <tom@talpey.com>, 
 Bharath SM <bharathsm@microsoft.com>, Jeff Layton <jlayton@kernel.org>, 
 Steve French <smfrench@gmail.com>, Pavel Shilovsky <piastry@etersoft.ru>, 
 linux-cifs@vger.kernel.org, samba-technical@lists.samba.org, 
 Anh Nguyen Hoang <anhnh.4work@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796227315; l=2649;
 i=anhnh.4work@gmail.com; s=20261127; h=from:subject:message-id;
 bh=mcqJLsapCY85sL0/TisKy/s4jFZwZTZB4cDyeeW0e4A=;
 b=9iV/D1UNIvsYZAGSdOkO1ay7FGc3RLYORka0Xc8CS51PEE1k/J8Ye12OHtsmO2itjaGHmxsjn
 HCuMO3/49V8B75cju2sCAdYHtZmsdVvr6JdetYznm/fa0Dvx858nPnu
X-Developer-Key: i=anhnh.4work@gmail.com; a=ed25519;
 pk=9NJ/0SKqaFZmt1/I5XY11TZSNY2ys6RWB3gvqzrLHmI=
X-Endpoint-Received: by B4 Relay for anhnh.4work@gmail.com/20261127 with auth_id=1662
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

sid_to_key_str() builds the description of the cifs.idmap key from a
SID. The identifier authority is a 48-bit big-endian number held in six
bytes, and the function assembles it by shifting authority[5]..[1] by 0,
8, 16, 24 and 32 bits. authority[0] is then shifted by 48 instead of 40,
which leaves bits 40-47 empty and puts the top byte in bits 48-55.

A SID whose first authority byte is not zero is therefore converted to
the wrong string, and the idmap upcall is asked to map a SID other than
the one the server sent.

The value can also need 14 hex digits, while SID_STRING_BASE_SIZE
reserves room for "-0x" plus 12. With a revision of two or three digits
the string no longer fits and sprintf() writes one or two bytes past
the size requested from kmalloc().

Shift authority[0] by 40 so that the authority is the 48-bit value the
comment and the buffer size expect.

Found by a static analysis tool.

Fixes: 193cdd8a2930 ("cifs: fix SID binary to string conversion")
Signed-off-by: Anh Nguyen Hoang <anhnh.4work@gmail.com>
---
Runtime test: QEMU, x86_64 defconfig + CIFS + KASAN, on cifs-next
5449fa133d3a, mounting a loopback SMB2.1 server with cifsacl returning a
SID with revision 255, authority 12:34:56:78:9a:bc, and 0 subauthorities.
Before the patch: KASAN reports a slab-out-of-bounds write past the
24-byte allocation and request-key receives "os:S-255-0x12003456789abc".
After the patch: no KASAN error and request-key receives
"os:S-255-0x123456789abc".

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1): fs/smb/client/cifsacl.o;
  no new warnings.
- checkpatch.pl --strict: no errors or warnings.

This patch was drafted with AI assistance (Claude, claude-fable-5-2).
---
 fs/smb/client/cifsacl.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/fs/smb/client/cifsacl.c b/fs/smb/client/cifsacl.c
index b23cb226c4d3..fd5a0b72f574 100644
--- a/fs/smb/client/cifsacl.c
+++ b/fs/smb/client/cifsacl.c
@@ -148,7 +148,7 @@ sid_to_key_str(struct smb_sid *sidptr, unsigned int type)
 	id_auth_val |= (unsigned long long)sidptr->authority[3] << 16;
 	id_auth_val |= (unsigned long long)sidptr->authority[2] << 24;
 	id_auth_val |= (unsigned long long)sidptr->authority[1] << 32;
-	id_auth_val |= (unsigned long long)sidptr->authority[0] << 48;
+	id_auth_val |= (unsigned long long)sidptr->authority[0] << 40;
 
 	/*
 	 * MS-DTYP states that if the authority is >= 2^32, then it should be

---
base-commit: 5449fa133d3aa0e0fe497b1fe793496b5c8f499f
change-id: 20261202-kbug-l990-73c0c4955bef

Best regards,
--  
Anh Nguyen Hoang <anhnh.4work@gmail.com>

