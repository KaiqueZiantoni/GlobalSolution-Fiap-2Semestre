"""Tomei, Doutor · Central de Acompanhamento.

Programa de terminal para quem cuida de vários pacientes: remédios, doses do dia,
alertas de clima e relatório para o médico.

Este arquivo só cuida dos menus. A lógica fica em:
    dados.py      ler e gravar os arquivos JSON e validar o que o usuário digita
    pacientes.py  pacientes e remédios
    doses.py      doses do dia e escalonamento
    clima.py      previsão, alertas e regras de clima
    relatorio.py  relatório para o médico

Como rodar (Python 3.10 ou mais novo, só a biblioteca padrão):
    python main.py
"""
import clima
import dados
import doses
import pacientes
import relatorio


def mostrar_menu(titulo, opcoes):
    """Mostra um menu numerado.

    Recebe: o título e uma lista de tuplas (tecla, texto).
    Devolve: a opção digitada pelo usuário, sem espaços.
    """
    print()
    print("=" * 52)
    print(f"  {titulo}")
    print("=" * 52)
    for tecla, texto in opcoes:
        print(f"  {tecla} · {texto}")
    return input("Escolha uma opção: ").strip()


def opcao_invalida(opcao):
    """Recebe a opção digitada e avisa que ela não existe no menu. Não devolve nada."""
    print(f"Opção '{opcao}' inválida. Digite um número do menu.")


def menu_pacientes(banco):
    """Submenu 1 · Pacientes e remédios. Recebe o banco de dados em memória; não devolve nada."""
    while True:
        opcao = mostrar_menu("1 · PACIENTES E REMÉDIOS", [
            ("1", "Listar pacientes"),
            ("2", "Ver os remédios de um paciente"),
            ("3", "Adicionar um remédio a um paciente"),
            ("0", "Voltar"),
        ])
        match opcao:
            case "1":
                pacientes.listar_pacientes(banco["pacientes"], banco["cuidadores"])
            case "2":
                pacientes.tela_ver_remedios(banco)
            case "3":
                pacientes.adicionar_remedio(banco)
            case "0":
                return
            case _:
                opcao_invalida(opcao)


def menu_doses(banco):
    """Submenu 2 · Doses do dia. Recebe o banco de dados em memória; não devolve nada."""
    while True:
        opcao = mostrar_menu("2 · DOSES DO DIA", [
            ("1", "Gerar as doses de hoje"),
            ("2", "Registrar \"tomei\""),
            ("3", "Marcar \"não tomou\""),
            ("4", "Listar doses sem registro"),
            ("5", "Rodar o escalonamento"),
            ("0", "Voltar"),
        ])
        match opcao:
            case "1":
                doses.tela_gerar_doses(banco)
            case "2":
                doses.tela_mudar_status(banco, "REGISTRADO")
            case "3":
                doses.tela_mudar_status(banco, "NAO_TOMOU")
            case "4":
                doses.tela_listar_sem_registro(banco)
            case "5":
                doses.tela_escalonamento(banco)
            case "0":
                return
            case _:
                opcao_invalida(opcao)


def menu_clima(banco):
    """Submenu 3 · Clima. Recebe o banco de dados em memória; não devolve nada."""
    while True:
        opcao = mostrar_menu("3 · CLIMA", [
            ("1", "Informar a previsão da semana"),
            ("2", "Ver a previsão atual"),
            ("3", "Gerar alertas"),
            ("4", "Listar alertas por nível"),
            ("0", "Voltar"),
        ])
        match opcao:
            case "1":
                clima.tela_informar_previsao(banco)
            case "2":
                clima.mostrar_previsao(banco["previsao"])
            case "3":
                clima.tela_gerar_alertas(banco)
            case "4":
                clima.tela_listar_alertas(banco)
            case "0":
                return
            case _:
                opcao_invalida(opcao)


def menu_relatorio(banco):
    """Submenu 4 · Relatório para o médico. Recebe o banco de dados em memória; não devolve nada."""
    while True:
        opcao = mostrar_menu("4 · RELATÓRIO PARA O MÉDICO", [
            ("1", "Gerar relatório (paciente e período)"),
            ("2", "Ver relatórios salvos"),
            ("0", "Voltar"),
        ])
        match opcao:
            case "1":
                relatorio.tela_relatorio(banco)
            case "2":
                relatorio.tela_listar_relatorios()
            case "0":
                return
            case _:
                opcao_invalida(opcao)


def menu_regras(banco):
    """Submenu 5 · Regras de clima. Recebe o banco de dados em memória; não devolve nada."""
    while True:
        opcao = mostrar_menu("5 · REGRAS DE CLIMA", [
            ("1", "Listar regras"),
            ("2", "Cadastrar regra nova"),
            ("0", "Voltar"),
        ])
        match opcao:
            case "1":
                clima.listar_regras(banco["regras_clima"])
            case "2":
                clima.tela_cadastrar_regra(banco)
            case "0":
                return
            case _:
                opcao_invalida(opcao)


def main():
    """Carrega os dados, mostra o menu principal até o usuário sair e salva tudo no fim.

    Não recebe nada e não devolve nada.
    """
    banco = dados.carregar_tudo()
    print("\nBem-vindo à Central de Acompanhamento do Tomei, Doutor.")
    print(f"{len(banco['pacientes'])} pacientes, {len(banco['posologias'])} remédios em acompanhamento. "
          f"Hoje é {dados.data_br(dados.hoje())}.")
    while True:
        opcao = mostrar_menu("TOMEI, DOUTOR · CENTRAL DE ACOMPANHAMENTO", [
            ("1", "Pacientes e remédios"),
            ("2", "Doses do dia"),
            ("3", "Clima"),
            ("4", "Relatório para o médico"),
            ("5", "Regras de clima"),
            ("0", "Sair"),
        ])
        match opcao:
            case "1":
                menu_pacientes(banco)
            case "2":
                menu_doses(banco)
            case "3":
                menu_clima(banco)
            case "4":
                menu_relatorio(banco)
            case "5":
                menu_regras(banco)
            case "0":
                if dados.salvar_tudo(banco):
                    print("Dados salvos. Até logo!")
                else:
                    print("Alguns arquivos não puderam ser salvos. Confira as mensagens acima.")
                break
            case _:
                opcao_invalida(opcao)


if __name__ == "__main__":
    try:
        main()
    except (KeyboardInterrupt, EOFError):
        print("\nPrograma encerrado. O que foi confirmado antes já está gravado.")
