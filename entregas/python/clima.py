"""Clima: previsão da semana, alertas que cruzam o clima com os remédios e regras de clima.

A previsão é uma lista de tuplas (dia, máxima, mínima, umidade, uv).
As regras ficam em dados/regras_clima.json, fora do código.
Mensagens para o paciente são curtas e de conduta simples; nunca falam de dose, troca ou suspensão.
"""
import csv
from datetime import date, timedelta

import dados
import pacientes

# Posição de cada campo da regra dentro da tupla da previsão
POSICAO_NA_PREVISAO = {"temp_max": 1, "temp_min": 2, "umidade_min": 3, "uv_max": 4}

# Cada evento usa um campo e uma comparação: calor usa a máxima, frio usa a mínima
CAMPO_DO_EVENTO = {
    "CALOR": ("temp_max", ">="),
    "FRIO": ("temp_min", "<="),
    "AR_SECO": ("umidade_min", "<"),
    "UV": ("uv_max", ">="),
}
NOME_DO_CAMPO = {"temp_max": "máxima", "temp_min": "mínima", "umidade_min": "umidade", "uv_max": "UV"}
UNIDADE_DO_CAMPO = {"temp_max": " °C", "temp_min": " °C", "umidade_min": "%", "uv_max": ""}

# Termos que uma mensagem de regra não pode ter: o sistema nunca sugere dose, troca ou suspensão
TERMOS_PROIBIDOS = ("suspend", "pare de tomar", "parar de tomar", "deixe de tomar", "não tome", "nao tome",
                    "troque", "trocar o remédio", "aumente", "diminua", "dobre", "pule a dose")

ARQUIVO_CSV = "alertas.csv"


# ---------------------------------------------------------------- previsão

def mostrar_previsao(previsao):
    """Mostra a previsão em tabela. Recebe a lista de tuplas da previsão; não devolve nada."""
    if not previsao:
        print("\nNenhuma previsão informada ainda.")
        return
    print(f"\n{'Dia':<12} {'Máxima':>8} {'Mínima':>8} {'Umidade':>8} {'UV':>5}")
    for dia, maxima, minima, umidade, uv in previsao:
        print(f"{dados.data_br(dia):<12} {dados.numero_br(maxima):>6} °C {dados.numero_br(minima):>5} °C "
              f"{umidade:>7.0f}% {dados.numero_br(uv):>5}")


def informar_previsao():
    """Pergunta a previsão dia a dia.

    Não recebe nada.
    Devolve: a lista de tuplas (dia, máxima, mínima, umidade, uv).
    """
    quantidade = dados.ler_inteiro("Quantos dias de previsão (1 a 7)? ", 1, 7)
    primeiro_dia = dados.ler_data("Primeiro dia", dados.hoje())
    inicio = date.fromisoformat(primeiro_dia)

    previsao = []
    for numero in range(quantidade):
        dia_iso = (inicio + timedelta(days=numero)).isoformat()
        print(f"\n{dados.data_br(dia_iso)}")
        maxima = dados.ler_numero("  Temperatura máxima (°C): ", -10, 50)
        minima = dados.ler_numero("  Temperatura mínima (°C): ", -10, maxima)
        umidade = dados.ler_numero("  Umidade mínima (%): ", 0, 100)
        uv = dados.ler_numero("  Índice UV máximo: ", 0, 20)
        previsao.append((dia_iso, maxima, minima, umidade, uv))
    return previsao


def tela_informar_previsao(banco):
    """Pede a previsão nova e grava depois da confirmação. Recebe o banco em memória; devolve True se gravou."""
    print("Previsão atual:")
    mostrar_previsao(banco["previsao"])
    if banco["previsao"] and not dados.confirmar("\nDigitar uma previsão nova no lugar desta?"):
        return False
    previsao = informar_previsao()
    mostrar_previsao(previsao)
    if not dados.confirmar("Confirmar e gravar esta previsão?"):
        print("Nada foi gravado.")
        return False
    banco["previsao"] = previsao
    dados.salvar_json("previsao", previsao)
    print("Previsão gravada em dados/previsao.json. Use 'Gerar alertas' para cruzar com os remédios.")
    return True


# ---------------------------------------------------------------- alertas

def passou_do_limiar(valor, operador, limiar):
    """Recebe o valor do clima, o operador da regra (>=, <=, <, >) e o limiar; devolve True se passou."""
    if operador == ">=":
        return valor >= limiar
    elif operador == "<=":
        return valor <= limiar
    elif operador == "<":
        return valor < limiar
    elif operador == ">":
        return valor > limiar
    else:
        print(f"Aviso: operador '{operador}' desconhecido em uma regra de clima.")
        return False


def grupos_em_uso(id_paciente, posologias, medicamentos, data_iso):
    """Monta o set com os grupos dos remédios que o paciente usa na data.

    Recebe: o id do paciente, as posologias, o catálogo de medicamentos e a data AAAA-MM-DD.
    Devolve: um set de grupos, por exemplo {'ANTI_HIPERTENSIVO', 'DIURETICO'}.
    """
    grupos = set()
    for posologia in pacientes.posologias_do_paciente(posologias, id_paciente, data_iso):
        medicamento = dados.buscar_por_id(medicamentos, posologia["id_medicamento"])
        if medicamento is not None:
            for grupo in medicamento["grupos"]:
                grupos.add(grupo)
    return grupos


def gerar_alertas(lista_pacientes, posologias, medicamentos, regras, previsao, primeiro_id):
    """Cruza cada dia da previsão com os remédios de cada paciente e com cada regra.

    Recebe: pacientes, posologias, medicamentos, regras de clima, a previsão (lista de tuplas)
            e o id a usar no primeiro alerta.
    Devolve: a lista de alertas gerados.
    """
    alertas = []
    proximo = primeiro_id
    for dia in previsao:
        data_iso = dia[0]
        for paciente in lista_pacientes:
            grupos = grupos_em_uso(paciente["id"], posologias, medicamentos, data_iso)
            for regra in regras:
                # a regra vale quando TODOS os grupos dela estão entre os do paciente (subconjunto)
                if not set(regra["grupos"]).issubset(grupos):
                    continue
                valor = dia[POSICAO_NA_PREVISAO[regra["campo"]]]
                if passou_do_limiar(valor, regra["operador"], regra["limiar"]):
                    alertas.append({
                        "id": proximo,
                        "id_paciente": paciente["id"],
                        "data": data_iso,
                        "id_regra": regra["id"],
                        "evento": regra["evento"],
                        "nivel": regra["nivel"],
                        "campo": regra["campo"],
                        "valor": valor,
                        "mensagem": regra["mensagem"],
                    })
                    proximo += 1
    return alertas


def descrever_valor(alerta):
    """Recebe um alerta e devolve o valor do clima em texto, como 'máxima 35,0 °C'."""
    campo = alerta["campo"]
    return f"{NOME_DO_CAMPO[campo]} {dados.numero_br(alerta['valor'])}{UNIDADE_DO_CAMPO[campo]}"


def rotulo_nivel(nivel):
    """Recebe o nível do alerta e devolve o rótulo para a tela, mais forte quanto mais grave."""
    if nivel == "URGENTE":
        return "[!!!] URGENTE"
    elif nivel == "CUIDADO":
        return "[!!]  CUIDADO"
    else:
        return "[!]   ATENÇÃO"


def prioridade_nivel(nivel):
    """Recebe o nível do alerta e devolve um número para ordenar: 0 é o mais grave."""
    if nivel == "URGENTE":
        return 0
    elif nivel == "CUIDADO":
        return 1
    else:
        return 2


def chave_alerta(alerta):
    """Recebe um alerta e devolve a chave de ordenação: data, depois gravidade, depois paciente."""
    return (alerta["data"], prioridade_nivel(alerta["nivel"]), alerta["id_paciente"])


def salvar_alertas_csv(alertas, lista_pacientes):
    """Grava todos os alertas em saida/alertas.csv (separado por ponto e vírgula, abre no Excel).

    Recebe: a lista de alertas e a lista de pacientes.
    Devolve: o caminho do arquivo gravado, ou None se deu erro.
    """
    dados.PASTA_SAIDA.mkdir(exist_ok=True)
    caminho = dados.PASTA_SAIDA / ARQUIVO_CSV
    ordenados = sorted(alertas, key=chave_alerta)
    try:
        with open(caminho, "w", encoding="utf-8-sig", newline="") as arquivo:
            escritor = csv.writer(arquivo, delimiter=";")
            escritor.writerow(["id", "data", "paciente", "evento", "nivel", "clima", "mensagem"])
            for alerta in ordenados:
                paciente = dados.buscar_por_id(lista_pacientes, alerta["id_paciente"])
                escritor.writerow([alerta["id"], dados.data_br(alerta["data"]), paciente["nome"], alerta["evento"],
                                   alerta["nivel"], descrever_valor(alerta), alerta["mensagem"]])
    except OSError as erro:
        print(f"Erro ao gravar {caminho.name}: {erro}")
        return None
    return caminho


def tela_gerar_alertas(banco):
    """Gera os alertas da previsão atual e grava depois da confirmação.

    Recebe: o banco de dados em memória (a lista de alertas é alterada).
    Devolve: o número de alertas gerados.
    """
    previsao = banco["previsao"]
    if not previsao:
        print("Informe a previsão da semana antes de gerar alertas.")
        return 0
    mostrar_previsao(previsao)
    novos = gerar_alertas(banco["pacientes"], banco["posologias"], banco["medicamentos"],
                          banco["regras_clima"], previsao, dados.proximo_id(banco["alertas"]))
    if not novos:
        print("\nNenhum alerta: o clima previsto não passa de nenhum limiar para os remédios em uso.")
        return 0

    print(f"\n{len(novos)} alertas gerados:")
    for alerta in sorted(novos, key=chave_alerta):
        paciente = dados.buscar_por_id(banco["pacientes"], alerta["id_paciente"])
        print(f"  {dados.data_br(alerta['data'])}  {rotulo_nivel(alerta['nivel'])}  {paciente['nome']:<28} "
              f"{descrever_valor(alerta)}")
        print(f"      \"{alerta['mensagem']}\"")

    if not dados.confirmar("\nConfirmar e gravar os alertas? (alertas antigos dos mesmos dias serão substituídos)"):
        print("Nada foi gravado.")
        return 0
    dias_da_previsao = set()
    for dia in previsao:
        dias_da_previsao.add(dia[0])
    mantidos = []
    for alerta in banco["alertas"]:
        if alerta["data"] not in dias_da_previsao:
            mantidos.append(alerta)
    banco["alertas"] = mantidos + novos
    dados.salvar_json("alertas", banco["alertas"])
    print(f"{len(novos)} alertas gravados em dados/alertas.json.")
    caminho = salvar_alertas_csv(banco["alertas"], banco["pacientes"])
    if caminho is not None:
        print(f"Planilha com todos os alertas: saida/{caminho.name}")
    return len(novos)


def tela_listar_alertas(banco):
    """Lista os alertas de um nível (ou de todos), em ordem de data. Recebe o banco; não devolve nada."""
    opcoes = ("ATENCAO", "CUIDADO", "URGENTE", "TODOS")
    nivel = dados.escolher_valor("Qual nível?", opcoes)
    escolhidos = []
    for alerta in banco["alertas"]:
        if nivel == "TODOS" or alerta["nivel"] == nivel:
            escolhidos.append(alerta)
    if not escolhidos:
        print(f"Nenhum alerta com nível {nivel}.")
        return
    escolhidos.sort(key=chave_alerta)
    print(f"\nAlertas ({nivel}): {len(escolhidos)}")
    for alerta in escolhidos:
        paciente = dados.buscar_por_id(banco["pacientes"], alerta["id_paciente"])
        print(f"  {dados.data_br(alerta['data'])}  {rotulo_nivel(alerta['nivel'])}  {paciente['nome']:<28} "
              f"{descrever_valor(alerta):<18} \"{alerta['mensagem']}\"")


# ---------------------------------------------------------------- regras

def descrever_condicao(regra):
    """Recebe uma regra e devolve a condição em texto, como 'máxima >= 32'."""
    casas = 0 if float(regra["limiar"]).is_integer() else 1
    return f"{NOME_DO_CAMPO[regra['campo']]} {regra['operador']} {dados.numero_br(regra['limiar'], casas)}"


def listar_regras(regras):
    """Mostra as regras de clima em tabela. Recebe a lista de regras; não devolve nada."""
    print(f"\n{'Nº':>3}  {'Evento':<8} {'Condição':<16} {'Nível':<9} Grupos de remédio · mensagem")
    print("-" * 100)
    for regra in regras:
        print(f"{regra['id']:>3}  {regra['evento']:<8} {descrever_condicao(regra):<16} {regra['nivel']:<9} "
              f"{' + '.join(regra['grupos'])}")
        print(f"{'':>48}\"{regra['mensagem']}\"")
    print(f"\nTotal: {len(regras)} regras (arquivo dados/regras_clima.json).")


def mensagem_permitida(mensagem):
    """Recebe a mensagem de uma regra e devolve o termo proibido encontrado, ou None se estiver ok."""
    texto = mensagem.lower()
    for termo in TERMOS_PROIBIDOS:
        if termo in texto:
            return termo
    return None


def tela_cadastrar_regra(banco):
    """Pergunta os dados de uma regra nova e grava depois da confirmação.

    Recebe: o banco de dados em memória (a lista de regras é alterada).
    Devolve: True se gravou, False se cancelou.
    """
    evento = dados.escolher_valor("Evento de clima:", dados.EVENTOS_CLIMA)
    campo, operador = CAMPO_DO_EVENTO[evento]
    match campo:
        case "temp_max" | "temp_min":
            limiar = dados.ler_numero(f"Limiar da {NOME_DO_CAMPO[campo]} em °C (alerta quando {operador} limiar): ", -10, 50)
        case "umidade_min":
            limiar = dados.ler_numero(f"Limiar da umidade em % (alerta quando {operador} limiar): ", 0, 100)
        case _:
            limiar = dados.ler_numero(f"Limiar do índice UV (alerta quando {operador} limiar): ", 0, 20)

    lista_grupos = pacientes.grupos_conhecidos(banco["medicamentos"], banco["regras_clima"])
    print("Grupos de remédio:")
    posicao = 1
    for grupo in lista_grupos:
        print(f"  {posicao} · {grupo}")
        posicao += 1
    grupos = []
    for numero in dados.ler_varios_numeros("Grupos da regra (vários = todos juntos), separados por vírgula: ",
                                           1, len(lista_grupos)):
        grupos.append(lista_grupos[numero - 1])

    nivel = dados.escolher_valor("Nível do alerta:", dados.NIVEIS_ALERTA)
    print("Mensagem para o paciente: curta e de conduta simples (beber água, evitar sol, medir pressão,")
    print("procurar um profissional). Nunca fale de dose, troca ou suspensão de remédio.")
    mensagem = dados.ler_texto("Mensagem (até 70 caracteres): ", 70)
    termo = mensagem_permitida(mensagem)
    while termo is not None:
        print(f"  A mensagem não pode ter '{termo}': o app nunca orienta mudança no remédio.")
        mensagem = dados.ler_texto("Mensagem (até 70 caracteres): ", 70)
        termo = mensagem_permitida(mensagem)

    regra = {
        "id": dados.proximo_id(banco["regras_clima"]),
        "evento": evento,
        "campo": campo,
        "operador": operador,
        "limiar": limiar,
        "grupos": grupos,
        "descricao_grupo": " + ".join(grupos),
        "nivel": nivel,
        "mensagem": mensagem,
    }
    print(f"\nNova regra: {evento} quando {descrever_condicao(regra)}, para {' + '.join(grupos)}, nível {nivel}.")
    print(f"  \"{mensagem}\"")
    if not dados.confirmar("Confirmar e gravar?"):
        print("Nada foi gravado.")
        return False
    banco["regras_clima"].append(regra)
    dados.salvar_json("regras_clima", banco["regras_clima"])
    print("Regra gravada em dados/regras_clima.json. Ela já vale na próxima vez que gerar alertas.")
    return True
