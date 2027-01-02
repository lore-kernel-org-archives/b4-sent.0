From: Emir Faruk Topal <topalemirfaruk1@gmail.com>
Date: Sat, 02 Jan 2027 14:45:27 +0300
Subject: [PATCH v2 1/4] tools/mm/page_owner_sort: NUL-terminate record text
 before remove_pattern()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-b4-page-owner-sort-fixes-v2-1-98ae62354c64@gmail.com>
References: <20270102-b4-page-owner-sort-fixes-v2-0-98ae62354c64@gmail.com>
In-Reply-To: <20270102-b4-page-owner-sort-fixes-v2-0-98ae62354c64@gmail.com>
To: vbabka@kernel.org, akpm@linux-foundation.org, hannes@cmpxchg.org, 
 david@kernel.org
Cc: caoyixuan2019@email.szu.edu.cn, linux-mm@kvack.org, audra@redhat.com, 
 topalemirfaruk1@gmail.com, ziy@nvidia.com, surenb@google.com, 
 mhocko@suse.com, brendan.jackman@linux.dev, liam@infradead.org, 
 rppt@kernel.org, aquini@redhat.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798890327; l=1653;
 i=topalemirfaruk1@gmail.com; s=20270102; h=from:subject:message-id;
 bh=4KO74hit68K2dQ0/HGzPL2iXAlgsAF+6zuQwN4zVWeA=;
 b=j+jXS2RWZSv6p42BIimn7SL1QV4JiiT3eGwfs1jZIfr5ye8TVhulC1Qst4keoY02HK+algUOM
 mjN4o4MiE4tCFbLnA0+wUCrOwv76hDrlietRxqt7pOdvovK/4tYCBe2
X-Developer-Key: i=topalemirfaruk1@gmail.com; a=ed25519;
 pk=sJyGqxY2+7IhwfepHMbk+wkQRiIqWUk3jbsPfB4XWlc=
X-Endpoint-Received: by B4 Relay for topalemirfaruk1@gmail.com/20270102 with auth_id=2091
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Emir Faruk Topal <linuxgundem@protonmail.com>

add_list() copies each page_owner record into list[list_size].txt with
memcpy(), but only writes the terminating NUL after the optional call to
remove_pattern().  remove_pattern() passes that buffer to regexec(),
which expects a NUL-terminated string and therefore reads past the end
of the allocation.

This happens on ordinary page_owner input whenever the sort is not by
allocation time, because the timestamp is stripped in that case.  With
AddressSanitizer, a normal record fails like this:

  ERROR: AddressSanitizer: heap-buffer-overflow
  READ of size 248
      #0 in regexec
      #1 in remove_pattern tools/mm/page_owner_sort.c:251
      #2 in add_list tools/mm/page_owner_sort.c:597

  0x... is located 0 bytes after 247-byte region

The allocation is already len + 1 bytes, so terminate the copy before
calling remove_pattern().  The later assignment of the terminator is
kept, because remove_pattern() may shorten the record.

Fixes: 63a150623a2b ("tools/mm: filter out timestamps for correct collation")
Signed-off-by: Emir Faruk Topal <linuxgundem@protonmail.com>
---
 tools/mm/page_owner_sort.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/tools/mm/page_owner_sort.c b/tools/mm/page_owner_sort.c
index 89e59bcba2..ff64315d03 100644
--- a/tools/mm/page_owner_sort.c
+++ b/tools/mm/page_owner_sort.c
@@ -593,6 +593,7 @@ static bool add_list(char *buf, int len, char *ext_buf)
 		return false;
 	}
 	memcpy(list[list_size].txt, buf, len);
+	list[list_size].txt[len] = 0;
 	if (sc.cmps[0] != compare_ts) {
 		len = remove_pattern(&ts_nsec_pattern, list[list_size].txt, len);
 	}

-- 
2.47.3

