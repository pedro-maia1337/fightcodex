/// Jogo que guarda as teclas seguradas. O menu de configurações limpa essa
/// lista ao abrir: sem isso, uma tecla solta com o menu aberto continuaria
/// "segurada" e o personagem seguiria andando sozinho ao voltar.
abstract interface class HeldKeysOwner {
  void releaseHeldKeys();
}
