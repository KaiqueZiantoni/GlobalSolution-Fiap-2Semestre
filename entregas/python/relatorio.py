"""Relatório para o médico: só o que fugiu do normal no período, na tela e em arquivo .txt.

O relatório mostra registros do app. Ele nunca sugere dose, troca ou suspensão de remédio.
"""
import textwrap
import unicodedata
from datetime import date, datetime, timedelta

import clima
import dados
import pacientes

LARGURA = 78


def dose_ja_venceu(dose, data_hoje, hora_agora):
    """Recebe uma dose, a data de hoje e a hora atual; devolve True se o horário da dose já passou."""
    if dose["data"] < data_hoje:
        return True
    elif dose["data"] == data_hoje:
        return dose["hora_prevista"] <= hora_agora
    else:
        return False


def doses_do_periodo(doses, id_paciente, inicio, fim):
    """Seleciona as doses do paciente no período cujo horário já passou.

    Recebe: a lista de doses, o id do paciente e as datas de início e fim (AAAA-MM-DD).
    Devolve: a lista das doses previstas no período.
    """
    data_hoje = dados.hoje()
    hora_agora = dados.hora_do_relogio()
    selecionadas = []
    for dose in doses:
        if dose["id_paciente"] != id_paciente:
            continue
        if inicio <= dose["data"] <= fim and dose_ja_venceu(dose, data_hoje, hora_agora):
            selecionadas.append(dose)
    return selecionadas


def contar_status(doses_periodo):
    """Recebe as doses do período e devolve um dicionário com a contagem de cada situação."""
    contagem = {"REGISTRADO": 0, "SEM_REGISTRO": 0, "NAO_TOMOU": 0, "PELO_CUIDADOR": 0}
    for dose in doses_periodo:
        contagem[dose["status"]] += 1
        if dose["status"] == "REGISTRADO" and dose["confirmado_por"] == "CUIDADOR":
            contagem["PELO_CUIDADOR"] += 1
    return contagem


def taxa_de_adesao(doses_periodo):
    """Recebe as doses do período e devolve a tupla (registradas, previstas, taxa de 0 a 1)."""
    previstas = len(doses_periodo)
    registradas = 0
    for dose in doses_periodo:
        if dose["status"] == "REGISTRADO":
            registradas += 1
    if previstas == 0:
        return (0, 0, 0.0)
    return (registradas, previstas, registradas / previstas)


def eventos_fora_do_normal(paciente, banco, doses_periodo, inicio, fim):
    """Junta tudo o que fugiu do normal no período.

    Recebe: o paciente, o banco de dados, as doses do período e as datas de início e fim.
    Devolve: uma lista de tuplas (data, hora, texto) em ordem de data e hora.
    """
    eventos = []
    for dose in doses_periodo:
        posologia = dados.buscar_por_id(banco["posologias"], dose["id_posologia"])
        remedio = pacientes.nome_do_remedio(banco["medicamentos"], posologia)
        periodo = dados.NOME_PERIODO[dose["periodo"]]
        if dose["status"] == "NAO_TOMOU":
            quem = "paciente" if dose["confirmado_por"] == "PACIENTE" else "cuidador"
            eventos.append((dose["data"], dose["hora_prevista"], f"Não tomou, informado pelo {quem}: {remedio} ({periodo})."))
        elif dose["status"] == "SEM_REGISTRO":
            texto = f"Dose sem registro: {remedio} ({periodo})."
            if dose["escalonamento"] == "AVISAR_CUIDADOR":
                texto += " O cuidador foi avisado."
            eventos.append((dose["data"], dose["hora_prevista"], texto))
        elif dose["confirmado_por"] == "CUIDADOR":
            eventos.append((dose["data"], dose["hora_prevista"],
                            f"Dose confirmada pelo cuidador às {dose['hora_registro']}: {remedio} ({periodo})."))

    for posologia in banco["posologias"]:
        if (posologia["id_paciente"] == paciente["id"] and posologia["origem"] == "POR_CONTA"
                and inicio <= posologia["data_inicio"] <= fim):
            remedio = pacientes.nome_do_remedio(banco["medicamentos"], posologia)
            uso = "uso contínuo" if posologia["tipo_uso"] == "CONTINUO" else f"até {dados.data_br(posologia['data_fim'])}"
            eventos.append((posologia["data_inicio"], "", f"Remédio novo comprado por conta: {remedio} ({uso})."))

    for alerta in banco["alertas"]:
        if alerta["id_paciente"] == paciente["id"] and inicio <= alerta["data"] <= fim:
            eventos.append((alerta["data"], "", f"Alerta de clima, {alerta['nivel'].lower()}: {clima.descrever_valor(alerta)}. "
                                                f"Mensagem enviada: \"{alerta['mensagem']}\""))

    eventos.sort()
    return eventos


def montar_relatorio(paciente, banco, inicio, fim):
    """Monta o texto do relatório.

    Recebe: o paciente, o banco de dados e as datas de início e fim (AAAA-MM-DD).
    Devolve: a lista de linhas do relatório.
    """
    doses_periodo = doses_do_periodo(banco["doses"], paciente["id"], inicio, fim)
    registradas, previstas, taxa = taxa_de_adesao(doses_periodo)
    contagem = contar_status(doses_periodo)
    dias = (date.fromisoformat(fim) - date.fromisoformat(inicio)).days + 1

    linhas = []
    linhas.append("=" * LARGURA)
    linhas.append("RELATÓRIO PARA O MÉDICO · Tomei, Doutor")
    linhas.append("=" * LARGURA)
    linhas.append(f"Paciente:   {paciente['nome']}, {paciente['idade']} anos")
    linhas.append(f"Condições:  {pacientes.descrever_condicoes(paciente)}")
    linhas.append(f"Cuidador:   {pacientes.descrever_cuidador(banco['cuidadores'], paciente['id_cuidador'])}")
    linhas.append(f"Período:    {dados.data_br(inicio)} a {dados.data_br(fim)} ({dias} dias)")
    linhas.append(f"Gerado em:  {datetime.now().strftime('%d/%m/%Y %H:%M')}")
    linhas.append("")
    linhas.append("REMÉDIOS DE USO CONTÍNUO")
    continuos = 0
    for posologia in pacientes.posologias_do_paciente(banco["posologias"], paciente["id"], fim):
        if posologia["tipo_uso"] == "CONTINUO":
            origem = "" if posologia["origem"] == "RECEITADO" else " · comprado por conta"
            linhas.append(f"  - {pacientes.nome_do_remedio(banco['medicamentos'], posologia)} · {posologia['quantidade']} · "
                          f"{pacientes.descrever_periodos(posologia['periodos'])}{origem}")
            continuos += 1
    if continuos == 0:
        linhas.append("  Nenhum.")
    linhas.append("")
    linhas.append("ADESÃO NO PERÍODO")
    if previstas == 0:
        linhas.append("  Nenhuma dose prevista no período.")
    else:
        linhas.append(f"  {registradas} de {previstas} doses registradas: {dados.numero_br(taxa * 100)}%")
        linhas.append(f"  Sem registro: {contagem['SEM_REGISTRO']} · Não tomou (informado): {contagem['NAO_TOMOU']} · "
                      f"Confirmadas pelo cuidador: {contagem['PELO_CUIDADOR']}")
    linhas.append("")
    linhas.append("O QUE FUGIU DO NORMAL (em ordem de data)")
    eventos = eventos_fora_do_normal(paciente, banco, doses_periodo, inicio, fim)
    if not eventos:
        linhas.append("  Nada fora do normal no período.")
    for data_evento, hora, texto in eventos:
        inicio_linha = f"  {dados.data_br(data_evento)[:5]} {hora:<5}  "
        linhas.append(textwrap.fill(texto, width=LARGURA, initial_indent=inicio_linha,
                                    subsequent_indent=" " * len(inicio_linha)))
    linhas.append("")
    linhas.append("-" * LARGURA)
    linhas.append(textwrap.fill("Este relatório mostra apenas o que foi registrado no app. Ele não sugere dose, "
                                "troca ou suspensão de remédio: qualquer mudança é decisão do médico.", width=LARGURA))
    return linhas


def nome_para_arquivo(texto):
    """Recebe um nome e devolve uma versão sem acentos e sem espaços, boa para nome de arquivo."""
    sem_acento = unicodedata.normalize("NFKD", texto).encode("ascii", "ignore").decode("ascii")
    return sem_acento.lower().replace(" ", "_")


def salvar_relatorio(linhas, paciente, inicio, fim):
    """Grava o relatório em saida/.

    Recebe: as linhas do relatório, o paciente e as datas de início e fim.
    Devolve: o caminho do arquivo gravado, ou None se deu erro.
    """
    dados.PASTA_SAIDA.mkdir(exist_ok=True)
    primeiro_nome = nome_para_arquivo(paciente["nome"].split()[0])
    caminho = dados.PASTA_SAIDA / f"relatorio_{paciente['id']:02d}_{primeiro_nome}_{inicio}_a_{fim}.txt"
    try:
        with open(caminho, "w", encoding="utf-8") as arquivo:
            arquivo.write("\n".join(linhas) + "\n")
    except OSError as erro:
        print(f"Erro ao gravar o relatório: {erro}")
        return None
    return caminho


def tela_relatorio(banco):
    """Pede paciente e período, mostra o relatório e oferece salvar em .txt.

    Recebe: o banco de dados em memória.
    Devolve: o caminho do arquivo salvo, ou None se não salvou.
    """
    paciente = pacientes.escolher_paciente(banco["pacientes"], banco["cuidadores"])
    if paciente is None:
        return None
    padrao_inicio = (date.today() - timedelta(days=13)).isoformat()
    inicio = dados.ler_data("Data inicial", padrao_inicio)
    fim = dados.ler_data("Data final", dados.hoje())
    while fim < inicio:
        print("  A data final não pode ser antes da inicial.")
        fim = dados.ler_data("Data final", dados.hoje())

    linhas = montar_relatorio(paciente, banco, inicio, fim)
    print()
    for linha in linhas:
        print(linha)
    if not dados.confirmar("\nSalvar este relatório em arquivo .txt?"):
        return None
    caminho = salvar_relatorio(linhas, paciente, inicio, fim)
    if caminho is not None:
        print(f"Relatório salvo em saida/{caminho.name}")
    return caminho


def tela_listar_relatorios():
    """Mostra os relatórios .txt já salvos na pasta saida/. Não recebe nada; devolve a quantidade encontrada."""
    arquivos = []
    if dados.PASTA_SAIDA.exists():
        for caminho in sorted(dados.PASTA_SAIDA.glob("relatorio_*.txt")):
            arquivos.append(caminho)
    if not arquivos:
        print("Nenhum relatório salvo ainda.")
        return 0
    print("\nRelatórios salvos na pasta saida/:")
    for caminho in arquivos:
        print(f"  {caminho.name}")
    return len(arquivos)
