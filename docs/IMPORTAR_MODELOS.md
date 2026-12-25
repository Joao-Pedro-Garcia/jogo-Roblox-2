# Modelos do Blender e sons originais (opcional)

O jogo funciona sem isto: tudo tem versão feita de peças nativas e sons embutidos do Roblox.

## Modelos (`assets/modelos`)
Treze modelos originais: os 12 produtos e a galinha. Todos usam a mesma textura (`paleta.png`).

1. No Studio: **Avatar** ou **Home > Import 3D** e escolha um `.fbx`.
2. Em *File General*, deixe a unidade em **Stud** e confira o tamanho: um produto tem de 0,8 a 1,8 stud de altura.
3. Renomeie o resultado com o nome do arquivo (ex.: `produto_arroz`, `galinha`).
4. Mova para `ReplicatedStorage > Assets > Meshes`. Na próxima vez que apertar Play, ele substitui a versão de peças.

A importação no Studio ainda **não foi testada**. Comece por um só e veja se a frente (o rosto) aponta para o corredor.

## Sons (`assets/audio`)
1. No painel do criador (create.roblox.com), envie os `.ogg` como áudio.
2. Cole o número de cada asset no campo `id` da linha correspondente em `src/shared/Sons.luau`. O campo `arquivo` diz qual é qual.
3. A música (`musica.ogg`, `musica_rapida.ogg`) e o ambiente só tocam depois disso.
