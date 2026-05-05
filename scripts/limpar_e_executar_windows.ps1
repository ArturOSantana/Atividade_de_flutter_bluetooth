# Script auxiliar para limpar caches locais e executar o projeto Flutter no Windows.
# Execute este script a partir da pasta raiz do projeto.

Write-Host "Limpando projeto Flutter..." -ForegroundColor Cyan
flutter clean

Write-Host "Removendo caches locais do projeto..." -ForegroundColor Cyan
Remove-Item -Recurse -Force ".\.dart_tool" -ErrorAction SilentlyContinue
Remove-Item -Recurse -Force ".\build" -ErrorAction SilentlyContinue
Remove-Item -Recurse -Force ".\android\.gradle" -ErrorAction SilentlyContinue

Write-Host "Baixando dependencias..." -ForegroundColor Cyan
flutter pub get

Write-Host "Verificando ambiente..." -ForegroundColor Cyan
flutter doctor -v

Write-Host "Executando aplicacao..." -ForegroundColor Cyan
flutter run
