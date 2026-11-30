"""Leitura e gravação dos arquivos de dados e leitura do que o usuário digita.

Tudo o que o programa guarda fica na pasta dados/, em arquivos JSON.
As funções ler_* repetem a pergunta até a resposta ser válida, então uma
digitação errada nunca derruba o programa.
"""
import json
from datetime import date, datetime
from pathlib import Path

PASTA_DADOS = Path(__file__).resolve().parent / "dados"
PASTA_SAIDA = Path(__file__).resolve().parent / "saida"

# Valores fixos do produto (anexo do guia)
PERIODOS = ("MANHA", "ALMOCO", "TARDE", "NOITE")
HORARIO_PERIODO = {"MANHA": "08:00", "ALMOCO": "12:00", "TARDE": "16:00", "NOITE": "20:00"}
NOME_PERIODO = {"MANHA": "manhã", "ALMOCO": "almoço", "TARDE": "tarde", "NOITE": "noite"}
TIPOS_USO = ("CONTINUO", "TEMPORARIO")
ORIGENS = ("RECEITADO", "POR_CONTA")
STATUS_DOSE = ("REGISTRADO", "SEM_REGISTRO", "NAO_TOMOU")
QUEM_CONFIRMOU = ("PACIENTE", "CUIDADOR")
EVENTOS_CLIMA = ("CALOR", "FRIO", "AR_SECO", "UV")
NIVEIS_ALERTA = ("ATENCAO", "CUIDADO", "URGENTE")

# Arquivos JSON que o programa lê ao abrir e grava ao sair
ARQUIVOS = ("pacientes", "cuidadores", "medicamentos", "posologias", "doses", "regras_clima", "alertas")


# ---------------------------------------------------------------- arquivos

def carregar_json(nome):
    """Lê o arquivo dados/<nome>.json.

    Recebe: o nome do arquivo, sem a extensão.
    Devolve: a lista guardada no arquivo, ou uma lista vazia se ele não existir ou estiver corrompido.
    """
    caminho = PASTA_DADOS / f"{nome}.json"
    try:
        with open(caminho, encoding="utf-8") as arquivo:
            conteudo = json.load(arquivo)
    except FileNotFoundError:
        print(f"Aviso: o arquivo {caminho.name} não foi encontrado. Começando com a lista vazia.")
        return []
    except json.JSONDecodeError:
        print(f"Aviso: o arquivo {caminho.name} está corrompido. Começando com a lista vazia.")
        return []
    if not isinstance(conteudo, list):
        print(f"Aviso: o arquivo {caminho.name} não contém uma lista. Começando com a lista vazia.")
        return []
    return conteudo


def salvar_json(nome, lista):
    """Grava uma lista no arquivo dados/<nome>.json.

    Recebe: o nome do arquivo, sem a extensão, e a lista a gravar.
    Devolve: True se gravou, False se houve erro.
    """
    PASTA_DADOS.mkdir(exist_ok=True)
    caminho = PASTA_DADOS / f"{nome}.json"
    try:
        with open(caminho, "w", encoding="utf-8") as arquivo:
            json.dump(lista, arquivo, ensure_ascii=False, indent=2)
    except OSError as erro:
        print(f"Erro ao gravar {caminho.name}: {erro}")
        return False
    return True


def carregar_previsao():
    """Lê dados/previsao.json.

    Não recebe nada.
    Devolve: a previsão como lista de tuplas (dia, máxima, mínima, umidade, uv).
    """
    previsao = []
    for dia in carregar_json("previsao"):
        previsao.append(tuple(dia))
    return previsao


def carregar_tudo():
    """Lê todos os arquivos de dados.

    Não recebe nada.
    Devolve: um dicionário com uma lista por arquivo, mais a previsão do tempo.
    """
    banco = {}
    for nome in ARQUIVOS:
        banco[nome] = carregar_json(nome)
    banco["previsao"] = carregar_previsao()
    return banco


def salvar_tudo(banco):
    """Grava todos os arquivos de dados.

    Recebe: o dicionário com as listas carregadas por carregar_tudo().
    Devolve: True se todos os arquivos foram gravados.
    """
    tudo_certo = True
    for nome in ARQUIVOS:
        if not salvar_json(nome, banco[nome]):
            tudo_certo = False
    # JSON não tem tupla: a previsão é gravada como lista e volta a ser tupla ao carregar
    if not salvar_json("previsao", banco["previsao"]):
        tudo_certo = False
    return tudo_certo


# ---------------------------------------------------------------- busca

def proximo_id(lista):
    """Recebe uma lista de dicionários com a chave "id" e devolve o próximo id livre."""
    maior = 0
    for item in lista:
        if item["id"] > maior:
            maior = item["id"]
    return maior + 1


def buscar_por_id(lista, id_procurado):
    """Recebe uma lista de dicionários e um id; devolve o dicionário com esse id ou None."""
    for item in lista:
        if item["id"] == id_procurado:
            return item
    return None


# ---------------------------------------------------------------- datas e horas

def hoje():
    """Não recebe nada; devolve a data de hoje no formato AAAA-MM-DD."""
    return date.today().isoformat()


def hora_do_relogio():
    """Não recebe nada; devolve a hora atual do computador no formato HH:MM."""
    return datetime.now().strftime("%H:%M")


def data_br(data_iso):
    """Recebe uma data AAAA-MM-DD e devolve no formato DD/MM/AAAA."""
    ano, mes, dia = data_iso.split("-")
    return f"{dia}/{mes}/{ano}"


def minutos_do_dia(hora):
    """Recebe uma hora HH:MM e devolve quantos minutos se passaram desde a meia-noite."""
    horas, minutos = hora.split(":")
    return int(horas) * 60 + int(minutos)


def numero_br(numero, casas=1):
    """Recebe um número e devolve o texto com vírgula decimal (ex.: 32,5)."""
    return f"{numero:.{casas}f}".replace(".", ",")


# ---------------------------------------------------------------- entrada do usuário

def ler_inteiro(mensagem, minimo, maximo):
    """Pergunta um número inteiro e repete até a resposta estar entre minimo e maximo.

    Recebe: o texto da pergunta e os limites aceitos.
    Devolve: o número digitado.
    """
    while True:
        resposta = input(mensagem).strip()
        try:
            numero = int(resposta)
        except ValueError:
            print(f"  '{resposta}' não é um número inteiro. Tente de novo.")
            continue
        if minimo <= numero <= maximo:
            return numero
        print(f"  Digite um número de {minimo} a {maximo}.")


def ler_numero(mensagem, minimo, maximo):
    """Pergunta um número (aceita vírgula ou ponto) e repete até estar entre minimo e maximo.

    Recebe: o texto da pergunta e os limites aceitos.
    Devolve: o número digitado, como float.
    """
    while True:
        resposta = input(mensagem).strip()
        try:
            numero = float(resposta.replace(",", "."))
        except ValueError:
            print(f"  '{resposta}' não é um número. Use, por exemplo, 32 ou 32,5.")
            continue
        if minimo <= numero <= maximo:
            return numero
        print(f"  Digite um valor entre {numero_br(minimo, 0)} e {numero_br(maximo, 0)}.")


def ler_texto(mensagem, tamanho_maximo):
    """Pergunta um texto e repete até ele não estar vazio nem passar do tamanho máximo.

    Recebe: o texto da pergunta e o número máximo de caracteres.
    Devolve: o texto digitado, sem espaços nas pontas.
    """
    while True:
        resposta = input(mensagem).strip()
        if resposta == "":
            print("  A resposta não pode ficar vazia.")
        elif len(resposta) > tamanho_maximo:
            print(f"  Use no máximo {tamanho_maximo} caracteres (você digitou {len(resposta)}).")
        else:
            return resposta


def ler_data(mensagem, padrao):
    """Pergunta uma data no formato DD/MM/AAAA; Enter vazio usa a data padrão.

    Recebe: o texto da pergunta e a data padrão (AAAA-MM-DD).
    Devolve: a data escolhida no formato AAAA-MM-DD.
    """
    while True:
        resposta = input(f"{mensagem} [Enter = {data_br(padrao)}]: ").strip()
        if resposta == "":
            return padrao
        try:
            return datetime.strptime(resposta, "%d/%m/%Y").date().isoformat()
        except ValueError:
            print(f"  '{resposta}' não é uma data válida. Use DD/MM/AAAA, por exemplo 17/11/2026.")


def ler_hora(mensagem):
    """Pergunta uma hora no formato HH:MM; Enter vazio usa o relógio do computador.

    Recebe: o texto da pergunta.
    Devolve: a hora no formato HH:MM.
    """
    while True:
        resposta = input(f"{mensagem} [Enter = relógio, {hora_do_relogio()}]: ").strip()
        if resposta == "":
            return hora_do_relogio()
        try:
            return datetime.strptime(resposta, "%H:%M").strftime("%H:%M")
        except ValueError:
            print(f"  '{resposta}' não é uma hora válida. Use HH:MM, por exemplo 09:40.")


def confirmar(mensagem):
    """Faz uma pergunta de sim ou não e repete até a resposta ser s ou n.

    Recebe: o texto da pergunta.
    Devolve: True para sim, False para não.
    """
    while True:
        resposta = input(f"{mensagem} (s/n): ").strip().lower()
        if resposta in ("s", "sim"):
            return True
        if resposta in ("n", "nao", "não"):
            return False
        print("  Responda s para sim ou n para não.")


def escolher_valor(titulo, valores):
    """Mostra uma lista numerada de valores e pede um número.

    Recebe: o título da pergunta e a tupla ou lista de valores possíveis.
    Devolve: o valor escolhido.
    """
    print(titulo)
    posicao = 1
    for valor in valores:
        print(f"  {posicao} · {valor}")
        posicao += 1
    numero = ler_inteiro("Número: ", 1, len(valores))
    return valores[numero - 1]


def ler_varios_numeros(mensagem, minimo, maximo):
    """Pede um ou mais números separados por vírgula (ex.: 1,4) e repete até todos serem válidos.

    Recebe: o texto da pergunta e os limites aceitos para cada número.
    Devolve: a lista de números, sem repetição, na ordem digitada.
    """
    while True:
        partes = input(mensagem).split(",")
        numeros = []
        valido = True
        for parte in partes:
            parte = parte.strip()
            if not parte.isdigit() or not minimo <= int(parte) <= maximo:
                print(f"  '{parte}' não vale. Digite números de {minimo} a {maximo} separados por vírgula.")
                valido = False
                break
            if int(parte) not in numeros:
                numeros.append(int(parte))
        if valido:
            return numeros
