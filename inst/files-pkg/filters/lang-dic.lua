--- lang-dic.lua – shared element, paratext and date dictionaries by ISO 639-1 language code
--- https://github.com/estedeahora/guri/tree/main/inst/files-pkg/filters/lang-dic.lua
--- The filter is part of the R package {guri}.
---
--- Copyright: © 2024 Pablo Santiago SERRATI
--- License: CC-by-nc-sa. The licence for this filter is the same as for the {guri} package
---          (see https://github.com/estedeahora/guri/).

return {
  elements = {
    en = { abstract = 'Abstract',        kw = 'Keywords',         TAB = 'Table',   FIG = 'Figure',     source = 'Source', note = 'Note',      ref = 'References'                 },
    es = { abstract = 'Resumen',         kw = 'Palabras claves',  TAB = 'Tabla',   FIG = 'Figura',     source = 'Fuente', note = 'Nota',      ref = 'Referencias bibliográficas' },
    pt = { abstract = 'Resumo',          kw = 'Palavras chave',   TAB = 'Tabela',  FIG = 'Figura',     source = 'Fonte',  note = 'Nota',      ref = 'Referências'                },
    fr = { abstract = 'Résumé',          kw = 'Mots clés',        TAB = 'Tableau', FIG = 'Figure',     source = 'Source', note = 'Notes',     ref = 'Bibliographie'              },
    it = { abstract = 'Sommario',        kw = 'Parole chiave',    TAB = 'Tabella', FIG = 'Figura',     source = 'Fonte',  note = 'Nota',      ref = 'Riferimenti bibliografici'  },
    de = { abstract = 'Zusammenfassung', kw = 'Schlüsselwörter ', TAB = 'Tabelle', FIG = 'Abbildung',  source = 'Quelle', note = 'Anmerkung', ref = 'Literatur'                  },
    zh = { abstract = '摘要',            kw = '关键词',            TAB = '表',      FIG = '图',         source = '来源',    note = '备注',      ref = '参考文献'                    }, -- Chino simplificado
    la = { abstract = 'Summarium',       kw = 'Keywords',         TAB = 'Tabula',  FIG = 'Descriptio', source = 'Source', note = 'Note',      ref = 'References'                 }  -- Latin (for Lorem Itsum in 'example')
  },
  paratext = {
    en = { credit = 'CRediT (Contributor Roles Taxonomy)', ack = 'Acknowledgements', funding = 'Funding statement',              data = 'Data availability statement', coi = 'Conflicts of Interest Statement'         },
    es = { credit = 'CRediT (Contributor Roles Taxonomy)', ack = 'Agradecimientos',  funding = 'Declaración de financiamiento',  data = 'Disponibilidad de datos',     coi = 'Declaración de conflictos de intereses'  },
    pt = { credit = 'CRediT (Contributor Roles Taxonomy)', ack = 'Reconhecimentos',  funding = 'Declaração de financiamento',    data = 'Disponibilidade de dados',    coi = 'Declaração de conflitos de interesses'   },
    fr = { credit = 'CRediT (Contributor Roles Taxonomy)', ack = 'Remerciements',    funding = 'Déclaration de financement',     data = 'Disponibilité des données',   coi = "Déclaration de conflits d'intérêts"      },
    it = { credit = 'CRediT (Contributor Roles Taxonomy)', ack = 'Ringraziamenti',   funding = 'Dichiarazione di finanziamento', data = 'Disponibilità dei dati',      coi = 'Dichiarazione di conflitti di interesse' },
    de = { credit = 'CRediT (Contributor Roles Taxonomy)', ack = 'Danksagungen',     funding = 'Finanzierungserklärung',         data = 'Datenverfügbarkeit',          coi = 'Erklärung von Interessenkonflikten'      },
    zh = { credit = 'CRediT (Contributor Roles Taxonomy)', ack = '致谢',             funding = '供资说明',                        data = '数据可用性',                   coi = '利益冲突声明'                             },
    la = { credit = 'CRediT (Contributor Roles Taxonomy)', ack = 'Agnitiones',       funding = 'Funding statement',              data = 'Data availability statement', coi = 'Disclosure statement'                    }
  },
  date = {
    en = { received = 'Received', accepted = 'Accepted',   epub = 'Published online'    },
    es = { received = 'Recibido', accepted = 'Aceptado',   epub = 'Publicado en línea'  },
    pt = { received = 'Recebido', accepted = 'Aceito',     epub = 'Publicado on-line'   },
    fr = { received = 'Reçu',     accepted = 'Accepté',    epub = 'Publié en ligne'     },
    it = { received = 'Ricevuto', accepted = 'Accettato',  epub = 'Pubblicato in linea' },
    de = { received = 'Erhalten', accepted = 'Akzeptiert', epub = 'Online veröffentlicht'},
    zh = { received = 'Received', accepted = 'Accepted',   epub = 'Published online'    },
    la = { received = 'Received', accepted = 'Accepted',   epub = 'Published online'    }
  }
}
