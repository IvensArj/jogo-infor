# Carrossel reutilizável

Abra `index.html` ou a Code Layer no Figma. Adicione arquivos, arraste fotos ou cole links em **Gerenciar imagens**. A quantidade é dinâmica. A opção **Imagem inteira** preserva a proporção, com larguras diferentes; **Preencher** usa cartões iguais e recorte. Altura e espaço são ajustáveis.

Para reutilizar em outro HTML, copie `carousel.js` e inclua:

```html
<image-carousel height="360" gap="20" fit="contain"></image-carousel>
<script src="carousel.js"></script>
<script>
document.querySelector('image-carousel').images = [
  { src: 'foto-vertical.jpg', alt: 'Descrição' },
  { src: 'foto-horizontal.jpg', alt: 'Outra descrição' }
];
</script>
```

Aceita qualquer quantidade de imagens, setas, teclado e rolagem por toque/trackpad. Sem dependências. A página de demonstração tenta salvar fotos no armazenamento local do navegador; arquivos muito grandes podem exceder a cota, mantendo as fotos apenas na sessão. Para distribuir permanentemente, coloque as fotos em `assets` e altere `defaults` em `app.js`.
