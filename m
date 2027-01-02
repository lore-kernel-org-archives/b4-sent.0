From: Joseph Morse <still_@mailum.com>
Date: Sat, 02 Jan 2027 07:04:37 -0500
Subject: [PATCH v2 2/2] selftests/mm: gup_longterm: skip unlink() when
 mkstemp() fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-cat5-gup-longterm-l1-v2-2-6ad494545f7c@mailum.com>
References: <20270102-cat5-gup-longterm-l1-v2-0-6ad494545f7c@mailum.com>
In-Reply-To: <20270102-cat5-gup-longterm-l1-v2-0-6ad494545f7c@mailum.com>
To: David Hildenbrand <david@kernel.org>, 
 John Hubbard <jhubbard@nvidia.com>, 
 Andrew Morton <akpm@linux-foundation.org>, 
 "Liam R. Howlett" <liam@infradead.org>, Vlastimil Babka <vbabka@kernel.org>, 
 Mike Rapoport <rppt@kernel.org>, Michal Hocko <mhocko@suse.com>, 
 Shuah Khan <shuah@kernel.org>
Cc: linux-mm@kvack.org, linux-kselftest@vger.kernel.org, 
 Joseph Morse <still_@mailum.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798891541; l=1025;
 i=still_@mailum.com; h=from:subject:message-id;
 bh=dCIahLlOKTsqNUndC78XhfYWo1VMrNJptKF1QBGBz4o=;
 b=/UT5KUg3vobihqCTyO87g6QTjMKqthMBbZC9iQqk62Wc4QSyZehjCbULgbZvipTXQsMQ/c5Rn
 LrrmRk8befADkO8En+qHUc8Mb4sKdw1f80CyU0Ayv5k0VoOiorhZNBQ
X-Developer-Key: i=still_@mailum.com; a=ed25519;
 pk=d7bcGc+qnTDxWd1aJoR3V3NFdLQI+2CPCFcfY0+641o=
X-Endpoint-Received: by B4 Relay for still_@mailum.com/default with auth_id=2077
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Only call unlink() and close() when mkstemp() returns a valid file
descriptor instead of unlinking an uncreated path on failure.

Signed-off-by: Joseph Morse <still_@mailum.com>
---
 tools/testing/selftests/mm/gup_longterm.c | 5 ++---
 1 file changed, 2 insertions(+), 3 deletions(-)

diff --git a/tools/testing/selftests/mm/gup_longterm.c b/tools/testing/selftests/mm/gup_longterm.c
index 50164e3d036717df1e86b55fcd4fbc2c03217eb5..ec9e5e00c5382a9d9bcea1909f17db2fb13a13b1 100644
--- a/tools/testing/selftests/mm/gup_longterm.c
+++ b/tools/testing/selftests/mm/gup_longterm.c
@@ -348,10 +348,9 @@ static void run_with_local_tmpfile(test_fn fn, const char *desc)
 	log_test_start("%s ... with local tmpfile", desc);
 
 	fd = mkstemp(filename);
-	if (fd < 0)
+	if (fd < 0) {
 		ksft_print_msg("mkstemp() failed (%s)\n", strerror(errno));
-
-	if (unlink(filename)) {
+	} else if (unlink(filename)) {
 		ksft_print_msg("unlink() failed (%s)\n", strerror(errno));
 		close(fd);
 		fd = -1;

-- 
2.47.3

