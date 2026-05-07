$files = Get-ChildItem -Filter '*.html'
$oldCss = '.certificate-box{display:none;background:linear-gradient(135deg,#4dd0e1,#07689f);color:white;padding:2rem;border-radius:12px;text-align:center;box-shadow:0 8px 20px rgba(0,0,0,0.2);margin-top:1.5rem;}'
$newCss = @'
.certificate-box{display:none;background:linear-gradient(135deg,#4dd0e1,#07689f);color:white;padding:2rem;border-radius:12px;text-align:center;box-shadow:0 8px 20px rgba(0,0,0,0.2);margin-top:1.5rem;}
.certificate-box .certificate-card{max-width:760px;margin:0 auto;padding:2rem;border:2px solid rgba(255,255,255,0.55);border-radius:18px;background:rgba(255,255,255,0.12);backdrop-filter:blur(8px);}
.certificate-box h2{margin-bottom:0.8rem;font-size:2rem;}
.certificate-box p{margin:0.6rem 0;line-height:1.6;}
.certificate-detail{margin:1rem 0;padding:1rem;border:1px dashed rgba(255,255,255,0.75);border-radius:12px;background:rgba(255,255,255,0.08);}
.certificate-detail strong{display:block;font-size:1.05rem;margin-bottom:0.4rem;color:#d6f5ff;}
.certificate-badge{display:inline-block;background:white;color:#07689f;padding:1rem 1.5rem;border-radius:999px;font-weight:700;margin-top:1rem;box-shadow:0 4px 10px rgba(0,0,0,0.2);}
.certificate-print{margin-top:1rem;background:white;color:#07689f;border:none;border-radius:8px;padding:0.9rem 1.5rem;font-weight:700;cursor:pointer;transition:transform 0.2s ease, background 0.2s ease;}
.certificate-print:hover{transform:translateY(-2px);background:#f1f1f1;}'@
$certificatePattern = '(?s)<div id="certificate-box" class="certificate-box">.*?<h2>Certificate of Completion</h2>.*?<p>Congratulations! You passed the (.*?) exam\.</p>.*?<p>Your score: <strong><span id="certificate-score"></span>%</strong></p>.*?<div class="certificate-badge">CERTIFIED</div>.*?<p>Keep learning and build your next project!</p>.*?</div>'
$certificateReplacement = @'
            <div id="certificate-box" class="certificate-box">
                <div class="certificate-card">
                    <h2>Certificate of Completion</h2>
                    <p>Congratulations! You passed the $1 exam.</p>
                    <div class="certificate-detail">
                        <strong>Course</strong>
                        <span>$1</span>
                    </div>
                    <div class="certificate-detail">
                        <strong>Score</strong>
                        <span><span id="certificate-score"></span>%</span>
                    </div>
                    <div class="certificate-detail">
                        <strong>Issued to</strong>
                        <span>CodeLearn Student</span>
                    </div>
                    <div class="certificate-badge">CERTIFIED</div>
                    <p>Keep learning and build your next project!</p>
                    <button type="button" class="certificate-print" onclick="printCertificate()">Print Certificate</button>
                </div>
            </div>'@

$scriptPattern = '(?s)<script>\s*function submitExam\(\) \{.*?</script>'

foreach ($file in $files) {
    $text = Get-Content -Raw -Path $file
    if ($text -notmatch '<div id="certificate-box" class="certificate-box">') {
        Write-Host "Skipping $($file.Name): no certificate box found"
        continue
    }

    $text = $text.Replace($oldCss, $newCss)
    $text = [regex]::Replace($text, $certificatePattern, $certificateReplacement, [System.Text.RegularExpressions.RegexOptions]::Singleline)

    $answersMatch = [regex]::Match($text, '(?s)const answers = (\{.*?\});')
    if (-not $answersMatch.Success) {
        Write-Host "Skipping script update for $($file.Name): answers object not found"
        continue
    }
    $answersJson = $answersMatch.Groups[1].Value

    $scriptReplacement = @'
    <script>
        function submitExam() {
            const form = document.getElementById("exam-form");
            const answers = ANSWERS_JSON;
            let correct = 0;
            for (const key in answers) {
                const selected = form.querySelector(`input[name="${key}"]:checked`);
                if (selected && selected.value === answers[key]) {
                    correct += 1;
                }
            }
            const score = Math.round((correct / Object.keys(answers).length) * 100);
            const result = document.getElementById("exam-result");
            const certificateBox = document.getElementById("certificate-box");
            const certificateScore = document.getElementById("certificate-score");
            result.style.display = "block";
            certificateScore.textContent = score;
            if (score >= 80) {
                result.textContent = `You scored ${score}% (${correct} out of ${Object.keys(answers).length} correct). Great work! You passed the exam.`;
                certificateBox.style.display = "block";
            } else {
                result.textContent = `You scored ${score}% (${correct} out of ${Object.keys(answers).length} correct). Keep studying and try again to earn your certificate.`;
                certificateBox.style.display = "none";
            }
        }

        function printCertificate() {
            const certificateBox = document.getElementById("certificate-box");
            const source = certificateBox.querySelector(".certificate-card").outerHTML;
            const printWindow = window.open("", "_blank");
            const styles = `body { margin:0; padding:2rem; background:#f4f7fb; font-family:Arial, sans-serif; }
                .certificate-card { max-width:760px; margin:0 auto; padding:3rem; border:8px solid #07689f; border-radius:20px; background:white; text-align:center; }
                .certificate-card h2 { margin-bottom:1rem; color:#07689f; font-size:2.5rem; }
                .certificate-card p { margin:0.75rem 0; color:#333; }
                .certificate-detail { margin:1rem 0; padding:1rem; border:1px dashed #07689f; border-radius:12px; }
                .certificate-detail strong { display:block; margin-bottom:0.4rem; color:#07689f; }
                .certificate-badge { display:inline-block; margin-top:1.5rem; padding:1rem 1.5rem; border-radius:999px; background:#07689f; color:white; font-weight:700; }
            `;
            printWindow.document.write(`<html><head><title>Certificate</title><style>${styles}</style></head><body>${source}</body></html>`);
            printWindow.document.close();
            printWindow.focus();
            printWindow.print();
        }
    </script>'@

    $scriptReplacement = $scriptReplacement -replace 'ANSWERS_JSON', $answersJson
    $text = [regex]::Replace($text, $scriptPattern, $scriptReplacement, [System.Text.RegularExpressions.RegexOptions]::Singleline)
    Set-Content -Path $file -Value $text
    Write-Host "Updated certificate layout in $($file.Name)"
}
