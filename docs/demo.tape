# Regenerate docs/demo.gif:  make demo   (needs https://github.com/charmbracelet/vhs)
Output docs/demo.gif
Set Shell bash
Set FontSize 17
Set Width 1180
Set Height 450
Set Padding 28
Set TypingSpeed 40ms
Set Theme "Catppuccin Mocha"

Hide
Type "source docs/demo-setup.sh && clear" Enter
Sleep 1s
Show

Type "# A key is on the clipboard. Store it:" Enter
Sleep 600ms
Type "copperkey add" Enter
Sleep 1.2s
Enter
Sleep 700ms
Enter
Sleep 700ms
Enter
Sleep 700ms
Type "LLM routing" Enter
Sleep 2s

Type "copperkey ls" Enter
Sleep 3s

Type "# Your terminal: the program gets the key" Enter
Type "copperkey run OPENROUTER_API_KEY -- python3 app.py" Enter
Sleep 2.5s

Type "# Captured output, as a coding agent reads it: masked" Enter
Type "copperkey run OPENROUTER_API_KEY -- python3 app.py | cat" Enter
Sleep 4s

Hide
Type "demo_cleanup" Enter
Sleep 500ms
